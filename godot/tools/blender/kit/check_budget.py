"""에셋이 예산(budget.json) 안인지 본다. 표준 라이브러리만 쓴다. 넘은 것이 있으면 1로 끝난다.

    python -I godot/tools/blender/kit/check_budget.py              godot/assets를 본다
    python -I godot/tools/blender/kit/check_budget.py --all        모델마다 세모 수를 모두 적는다
    python -I godot/tools/blender/kit/check_budget.py --strict     갚기로 한 빚도 넘은 것으로 센다
    python -I godot/tools/blender/kit/check_budget.py --self-test  이 스크립트를 시험한다

Blender도 Godot도 켜지 않고 GLB와 그림의 머리말만 읽는다. 보는 것은 넷이다.

1. 모델 하나: 크기로 갈래를 정해 LOD0의 세모 수를 재고, LOD1이 있는지와 얼마나 가벼운지 본다.
2. 그림: 모델이 가리키는 그림이 있는지, 크기가 한 장의 한도 안인지, .import가 함께 있는지, 재질 하나가 그림 한 벌만 쓰는지 본다.
3. 장소: 배치표대로 놓았을 때 LOD0의 세모를 모두 더한다. 같은 의자를 열한 번 놓으면 열한 번 센다.
4. 그림이 차지하는 VRAM: 장소에 든 묶음의 그림을 모두 .import의 설정대로 셈한다. .import가 없으면 Godot이 기본값(압축 없음, 밉맵 없음)으로 가져오므로 그렇게 세고, 넘은 것으로도 알린다.

세지 못한 그림과 모델은 이름을 적어 알린다. 앱 전체의 VRAM(budget.json의 runtime)은 파일만 읽어서는 알 수 없으므로 여기서 보지 않는다.
"""
import argparse
import collections
import fnmatch
import itertools
import json
import os
import pathlib
import re
import struct
import sys
import tempfile
import urllib.parse

KIT = pathlib.Path(__file__).resolve().parent
ASSETS = KIT.parents[2] / 'assets'
MB = 1024 * 1024
MODELS = {'.glb', '.gltf', '.fbx', '.obj', '.dae', '.blend', '.vrm'}
PICTURES = {'.png', '.jpg', '.jpeg'}
OTHER_PICTURES = {'.webp', '.bmp', '.tga', '.svg', '.exr', '.hdr', '.dds', '.ktx', '.ktx2', '.ctex'}  # Godot은 읽지만 여기서는 크기를 모른다
MAPS = ('albedo', 'normal', 'orm', 'emission')


# ---------- 파일 읽기 ----------
def picture_size(data):
    """PNG와 JPEG의 (너비, 높이, 투명한 곳이 있을 수 있는가)."""
    if data[:8] == b'\x89PNG\r\n\x1a\n':
        return (*struct.unpack('>II', data[16:24]), data[25] in (4, 6) or b'tRNS' in data[:4096])
    if data[:2] == b'\xff\xd8':
        i = 2
        while i + 9 < len(data):
            mark, size = data[i + 1], struct.unpack('>H', data[i + 2:i + 4])[0]
            if 0xC0 <= mark <= 0xCF and mark not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack('>HH', data[i + 5:i + 9])
                return w, h, False
            i += 2 + size
    raise ValueError('PNG도 JPEG도 아니어서 크기를 읽지 못한다')


def product(a, b):
    return [[sum(a[r][k] * b[k][c] for k in range(4)) for c in range(4)] for r in range(4)]


def placing(node):
    """노드의 자리, 회전, 크기를 4x4 행렬로."""
    if 'matrix' in node:  # glTF는 열부터 적는다
        return [[node['matrix'][c * 4 + r] for c in range(4)] for r in range(4)]
    x, y, z, w = node.get('rotation', (0, 0, 0, 1))
    s, t = node.get('scale', (1, 1, 1)), node.get('translation', (0, 0, 0))
    turn = ((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
            (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
            (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)))
    return [[turn[r][c] * s[c] for c in range(3)] + [t[r]] for r in range(3)] + [[0, 0, 0, 1]]


class Model:
    """GLB 하나. 물건 하나로 본다.

    nodes: 메시가 달린 노드의 이름과 세모 수. lod0와 lod1은 그 거리에서 실제로 그리는 수다.
    이름에 _LOD가 없는 노드(화면, 전구)는 가까이서도 멀리서도 그리므로 양쪽에 모두 센다.
    """

    def __init__(self, path):
        data = path.read_bytes()
        if data[:4] != b'glTF' or len(data) < 20:
            raise ValueError('GLB가 아니다')
        size = struct.unpack('<I', data[12:16])[0]
        self.doc = json.loads(data[20:20 + size])
        self.path = path
        self.nodes = collections.Counter()
        self.low, self.high = [float('inf')] * 3, [float('-inf')] * 3
        nodes = self.doc.get('nodes', [])
        scenes = self.doc.get('scenes')
        inside = {c for n in nodes for c in n.get('children', [])}
        for i in scenes[self.doc.get('scene', 0)].get('nodes', []) if scenes else [i for i in range(len(nodes)) if i not in inside]:
            self._walk(i, placing({}))
        level = {name: re.search(r'_LOD(\d+)(\.\d+)?$', name) for name in self.nodes}
        count = lambda want: sum(n for name, n in self.nodes.items() if not level[name] or level[name][1] == want)
        self.has_lod1 = any(m and m[1] == '1' for m in level.values())
        self.odd = [name for name, m in level.items() if m and m[1] not in ('0', '1')]
        self.lod0, self.lod1 = count('0'), count('1')

    def _walk(self, i, above):
        node = self.doc['nodes'][i]
        here = product(above, placing(node))
        if 'mesh' in node:
            for part in self.doc['meshes'][node['mesh']]['primitives']:
                spots = self.doc['accessors'][part['attributes']['POSITION']]
                n = self.doc['accessors'][part['indices']]['count'] if 'indices' in part else spots['count']
                self.nodes[node.get('name', f'node{i}')] += {4: n // 3, 5: max(0, n - 2), 6: max(0, n - 2)}.get(part.get('mode', 4), 0)
                for corner in itertools.product(*zip(spots['min'], spots['max'])) if 'min' in spots and 'max' in spots else ():
                    for k in range(3):
                        v = sum(here[k][j] * corner[j] for j in range(3)) + here[k][3]
                        self.low[k], self.high[k] = min(self.low[k], v), max(self.high[k], v)
        for child in node.get('children', []):
            self._walk(child, here)

    @property
    def longest(self):
        """가장 긴 변(미터). 크기를 모르면 0이라 가장 빡빡한 갈래에 든다."""
        return max(0.0, *(h - l for h, l in zip(self.high, self.low)))

    def pictures(self):
        """(이름, 바깥 파일의 경로). GLB가 품은 그림이면 경로가 None이다."""
        for i, image in enumerate(self.doc.get('images', [])):
            if 'bufferView' in image or image.get('uri', '').startswith('data:'):
                yield image.get('name') or f'그림 {i}', None
            else:
                uri = urllib.parse.unquote(image.get('uri', ''))
                yield uri, pathlib.Path(os.path.normpath(self.path.parent / uri))

    def sets(self):
        """재질마다 쓰는 그림 벌의 이름. campus_table_albedo.png와 campus_table_orm.png는 한 벌이다."""
        for m in self.doc.get('materials', []):
            spots = [m.get('normalTexture'), m.get('occlusionTexture'), m.get('emissiveTexture')]
            spots += [m.get('pbrMetallicRoughness', {}).get(k) for k in ('baseColorTexture', 'metallicRoughnessTexture')]
            stems = set()
            for s in filter(None, spots):
                image = self.doc['images'][self.doc['textures'][s['index']]['source']]
                name = pathlib.PurePosixPath(urllib.parse.unquote(image.get('uri') or image.get('name') or '?')).stem
                stems.add(re.sub(rf'_({"|".join(MAPS)})$', '', name))
            yield m.get('name', '이름 없는 재질'), stems


def import_note(path):
    return path.with_name(path.name + '.import')


def picture_vram(path):
    """(VRAM에서 차지하는 바이트, 압축하지 않고 들어오는가). .import에 없는 설정은 Godot의 기본값(압축 없음, 밉맵 없음)이다."""
    w, h, clear = picture_size(path.read_bytes())
    note = import_note(path)
    have = dict(re.findall(r'^([\w/]+)=(.*)$', note.read_text(encoding='utf8'), re.M)) if note.is_file() else {}
    limit = int(have.get('process/size_limit', 0))
    if 0 < limit < max(w, h):  # Godot이 가져오면서 긴 변을 여기까지 줄인다
        w, h = w * limit / max(w, h), h * limit / max(w, h)
    if have.get('compress/mode') == '4':
        each = 1
    elif have.get('compress/mode') == '2':  # BC1만 반 바이트고 BC3, BC5, BC7은 1바이트다
        each = 1 if clear or have.get('compress/high_quality') == 'true' or have.get('compress/normal_map') == '1' else 0.5
    else:
        each = 4
    return w * h * each * (4 / 3 if have.get('mipmaps/generate') == 'true' else 1), each == 4


# ---------- 배치표 읽기: 물건 → 놓는 수 ----------
def read_room(home, layer):
    data = json.loads((home / layer['file']).read_text(encoding='utf8'))
    pack = layer['file'].split('/')[0]
    out = collections.Counter(f'{pack}/{p["prop"]}' for p in data['props'])
    out[f'{pack}/blind_slat'] += sum(s['count'] for s in data.get('slats', []))
    out.update(f'{pack}/{name}' for name in layer.get('also', []))
    return out


def read_desk(home, layer):
    data = json.loads((home / layer['file']).read_text(encoding='utf8'))
    pack = layer['file'].split('/')[0]
    return collections.Counter(f'{pack}/{item["prop"]}' for item in data['sets'][layer['set']]['items'])


def read_season(home, layer):
    data = json.loads((home / layer['file']).read_text(encoding='utf8'))
    pack = layer['file'].split('/')[0]
    return collections.Counter(f'{pack}/{pathlib.PurePosixPath(p["model"]).stem}' for p in data['props'])


def read_view(home, layer):
    """창밖은 GLB 하나에 여러 물건이 들어 있어 '묶음/파일#노드'로 센다."""
    data = json.loads((home / layer['file']).read_text(encoding='utf8'))
    pack = layer['file'].split('/')[0]
    trees, life = f'{pack}/outside_trees#', f'{pack}/outside_life#'
    out = collections.Counter({f'{pack}/outside': 1, trees + 'fallen': 1, trees + 'hedge': len(data['hedges'])})
    for t in data['trees']:
        out.update([f'{trees}leaf_{t["kind"]}', f'{trees}trunk_{t["kind"]}'])
    for lamp in data['lamps']:
        out.update([life + 'lamp_post', f'{life}banner_{lamp["banner"]}'])
    out.update(life + p['kind'] for p in data['people'])
    out.update({life + 'bench': len(data['benches']), life + 'parasol': len(data['parasols'])})
    return out


READERS = {'room': read_room, 'desk': read_desk, 'season': read_season, 'view': read_view}


# ---------- 검사 ----------
class Check:
    def __init__(self, home, budget):
        self.home, self.budget = home, budget
        self.over, self.debts, self.notes, self.rows, self.sums = [], [], [], [], []
        self.models = {}
        self.skipped, self.loose, self.bare = [], [], 0  # 세지 않은 모델, 장소의 합계에 없는 그림, .import가 없는 그림의 수
        self.links = collections.defaultdict(set)  # 묶음 → 그 모델들이 가리키는 그림
        self._models()
        self._pictures()
        self._places()

    def kind_of(self, name, model):
        kinds = self.budget['kinds']
        named = [k for k in kinds if name in k.get('props', [])]
        return (named or [k for k in kinds if 'props' not in k and model.longest <= k.get('longest_m', float('inf'))])[0]

    def _models(self):
        rule = self.budget['lod1']
        pardons = {e['prop']: e for e in self.budget['exceptions']}
        for path in sorted(self.home.rglob('*')):
            if path.suffix.lower() not in MODELS:
                continue
            parts = path.relative_to(self.home).with_suffix('').parts
            if 'models' not in parts:
                self.skipped.append(path.relative_to(self.home).as_posix())
                continue
            name = '/'.join(p for p in parts if p != 'models')
            if path.suffix.lower() != '.glb':
                self.over.append(f'{name}: 모델은 GLB로 넣는다({path.name})')
                continue
            try:
                model = self.models[name] = Model(path)
                self._picture_links(name, model)
            except (ValueError, KeyError, IndexError, TypeError, RecursionError, struct.error) as e:
                self.over.append(f'{name}: GLB를 읽지 못한다({type(e).__name__}: {e})')
                continue
            kind, pardon = self.kind_of(name, model), pardons.pop(name, {})
            ratio = model.lod1 / model.lod0 if model.has_lod1 and model.lod0 else None
            self.rows.append((name, kind, model, ratio))
            if not model.lod0:
                self.over.append(f'{name}: LOD0에 그릴 것이 없다')
            if model.odd:
                self.over.append(f'{name}: LOD는 0과 1만 둔다({", ".join(model.odd)})')
            faults = {}  # 예외에 적는 이름 → (지금 값, 한도, 말)
            if model.lod0 > kind['lod0']:
                faults['lod0'] = model.lod0, kind['lod0'], lambda cap: f'LOD0 세모 {model.lod0:,}개, 한도 {cap:,}개({kind["name"]})'
            if kind.get('lod1', True) and model.lod0 > rule['above']:
                if ratio is None:
                    faults['no_lod1'] = True, False, lambda cap: f'LOD1이 없다. LOD0이 {rule["above"]}개를 넘으면({model.lod0:,}개) 있어야 한다'
                elif ratio > rule['ratio']:
                    faults['lod1_ratio'] = ratio, rule['ratio'], lambda cap: f'LOD1이 LOD0의 {ratio:.1%}({model.lod1:,}/{model.lod0:,}), 한도 {cap:.0%}'
            worse = [say(pardon.get(key, limit)) for key, (have, limit, say) in faults.items() if have > pardon.get(key, limit)]
            self.over += [f'{name}: {line}' for line in worse]
            if faults and not worse and 'fix' in pardon:
                self.debts.append(f'{name}: {pardon["fix"]}')
            self.notes += [f'{name}: 이제 예산 안이다. budget.json의 exceptions에서 {key}을(를) 지운다' for key in ('lod0', 'no_lod1', 'lod1_ratio') if key in pardon and key not in faults]
        self.notes += [f'{name}: 그런 모델이 없다. budget.json의 exceptions에서 지운다' for name in pardons]

    def _picture_links(self, name, model):
        links = list(model.pictures())
        inside = [label for label, path in links if path is None]
        lost = [label for label, path in links if path and not path.is_file()]
        if inside:
            self.over.append(f'{name}: 그림을 GLB 안에 품고 있다({", ".join(inside)}). textures 폴더에 따로 두고 가리킨다')
        if lost:
            self.over.append(f'{name}: 가리키는 그림이 없다({", ".join(lost)})')
        self.links[name.split('/')[0]].update(path for _, path in links if path and path.is_file())
        for material, stems in model.sets():
            if len(stems) > 1:
                self.over.append(f'{name}: 재질 {material}이(가) 그림을 {len(stems)}벌 쓴다({", ".join(sorted(stems))}). 재질 하나에 한 벌, 이름은 묶음_albedo, 묶음_normal, 묶음_orm이다')

    def label(self, path):
        return path.relative_to(self.home).as_posix() if path.is_relative_to(self.home) else path.as_posix()

    def _pictures(self):
        """에셋 폴더의 그림을 자리와 형식을 가리지 않고 모두 본다. 크기를 모르는 그림은 장소와 textures 폴더에 두지 못한다."""
        self.pictures = {}  # 경로 → (VRAM 바이트, 압축하지 않는가)
        side = self.budget['texture']['side']
        packs = {pack for place in self.budget['places'] for pack in place['packs']}
        for path in sorted({p for p in self.home.rglob('*') if p.is_file()}.union(*self.links.values())):
            label, kind = self.label(path), path.suffix.lower()
            if kind in OTHER_PICTURES:
                if 'textures' in label.split('/') or label.split('/')[0] in packs:
                    self.over.append(f'{label}: 크기를 알 수 없는 형식이다. 그림은 PNG나 JPEG로 넣는다')
                else:
                    self.loose.append(path)
            if kind not in PICTURES:
                continue
            try:
                w, h, _ = picture_size(path.read_bytes())
                size, _ = self.pictures[path] = picture_vram(path)
            except (ValueError, IndexError, struct.error) as e:
                self.over.append(f'{label}: {e}')
                continue
            if w * h > side * side:
                self.over.append(f'{label}: 그림이 {w}×{h}, 한도는 {side}×{side} 한 장의 넓이')
            if not import_note(path).is_file():
                self.bare += 1
                self.over.append(f'{label}: .import가 없다. Godot 기본값(압축 없음)으로 들어와 VRAM {size / MB:.1f}MB를 쓴다')

    def _count(self, spot):
        """'묶음/파일'이나 '묶음/파일#노드'의 LOD0 세모 수. 없으면 None."""
        name, _, node = spot.partition('#')
        model = self.models.get(name)
        if model is None or not node:
            return model and model.lod0
        return model.nodes.get(node + '_LOD0')

    def _places(self):
        placed, counted = set(), set()
        for place in self.budget['places']:
            placed.update(place['packs'])
            for layer in place['layers']:
                try:
                    items = READERS[layer['read']](self.home, layer)
                except (OSError, ValueError, KeyError, TypeError) as e:
                    self.over.append(f'{place["name"]} {layer["name"]}: 배치표 {layer["file"]}을(를) 읽지 못한다({type(e).__name__}: {e})')
                    continue
                count = {spot: self._count(spot) for spot in items}
                lost = [spot for spot, one in count.items() if one is None]
                if lost:
                    self.over.append(f'{place["name"]} {layer["name"]}: {layer["file"]}에 있는 모델 {len(lost)}개가 없다({", ".join(lost[:6])}{" 등" if len(lost) > 6 else ""})')
                total = sum((one or 0) * items[spot] for spot, one in count.items())
                self._sum(f'{place["name"]} {layer["name"]}', total, layer['lod0'], '세모 {:,.0f}개')
            linked = set().union(*(self.links[pack] for pack in place['packs']))
            used = {path for path in self.pictures if (path in linked or self.label(path).split('/')[0] in place['packs'])
                    and not any(fnmatch.fnmatch(self.label(path), p) for p in place.get('not_loaded', []))}
            counted |= used
            total = sum(self.pictures[path][0] for path in used)
            self.notes += [f'{self.label(path)}: 압축하지 않고 가져온다({self.pictures[path][0] / MB:.1f}MB). .import를 고친다'
                           for path in sorted(used) if self.pictures[path][1] and import_note(path).is_file()]
            self._sum(f'{place["name"]} 그림', total / MB, place['texture_vram_mb'], 'VRAM {:,.1f}MB')
        self.loose += self.pictures.keys() - counted
        packs = sorted({name.split('/')[0] for name in self.models} - placed)
        self.notes += [f'{pack}: 어느 장소에도 적혀 있지 않아 방 전체의 합계는 세지 않는다. budget.json의 places에 더한다' for pack in packs]

    def _sum(self, label, have, limit, text):
        self.sums.append(f'{label}: {text.format(have)} / {limit:,} ({have / limit:.0%})')
        if have > limit:
            self.over.append(f'{label}: {text.format(have)}, 한도 {limit:,}')

    def report(self, everything=False, strict=False):
        if everything:
            for name, kind, m, ratio in self.rows:
                far = '-' if ratio is None else f'{m.lod1:,} ({ratio:.0%})'
                print(f'{name:32} {m.longest:7.2f}m  {kind["id"]:10} LOD0 {m.lod0:6,}  LOD1 {far}')
            print()
        print(f'모델 {len(self.models)}개')
        for title, lines in (('합계', self.sums), ('알림', self.notes), ('갚을 빚(지금보다 나빠지면 넘은 것으로 센다)', self.debts), ('예산을 넘은 것', self.over)):
            if lines:
                print(f'\n{title} {len(lines)}개', *(f'  {line}' for line in lines), sep='\n')
        if self.skipped:
            print(f'\nmodels 폴더에 있지 않아 세지 않은 모델 {len(self.skipped)}개: ' + ', '.join(self.skipped))
        if self.loose:
            print(f'\n장소의 VRAM 합계에 넣지 않은 그림 {len(self.loose)}개(장소에 없는 묶음이거나 budget.json의 not_loaded에 적은 것)')
            for folder, paths in itertools.groupby(sorted(self.loose), lambda path: path.parent):
                paths = list(paths)
                known = [self.pictures[path] for path in paths if path in self.pictures]
                raw = sum(raw for _, raw in known)
                more = [f'압축하지 않은 것 {raw}개'] * (raw > 0) + [f'크기를 모르는 {len(paths) - len(known)}개는 빼고'] * (len(known) < len(paths))
                print(f'  {self.label(folder) if folder != self.home else "맨 위 폴더"} {len(paths)}개, VRAM {sum(size for size, _ in known) / MB:.1f}MB'
                      + (f'({", ".join(more)})' if more else '') + ': ' + ', '.join(path.name for path in paths))
        if self.bare:
            print(f'\n.import가 없는 그림 {self.bare}개는 {KIT.name}/README.md의 "Godot으로 가져오는 설정"대로 만들어 그림과 함께 커밋한다')
        bad = len(self.over) + (len(self.debts) if strict else 0)
        print('\n' + (f'예산을 {bad}군데 넘었다' if bad else '예산 안이다'))
        return 1 if bad else 0


# ---------- 시험 ----------
def make_glb(path, parts, images=(), material=None, size=0.1, loop=False):
    """시험용 GLB. parts: 노드 이름 → 세모 수. 점은 넣지 않고 머리말만 진짜처럼 적는다."""
    doc = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(parts)))}], 'nodes': [], 'meshes': [], 'accessors': []}
    for i, (name, tris) in enumerate(parts.items()):
        doc['nodes'].append({'name': name, 'mesh': i})
        doc['meshes'].append({'primitives': [{'attributes': {'POSITION': i * 2}, 'indices': i * 2 + 1}]})
        doc['accessors'] += [{'count': tris * 3, 'min': [0, 0, 0], 'max': [size, 0.01, 0.01]}, {'count': tris * 3}]
    if loop:
        doc['nodes'][0]['children'] = [0]
    if images:
        doc['images'] = [{'uri': u} for u in images]
        doc['textures'] = [{'source': i} for i in range(len(images))]
        doc['materials'] = [material or {'name': 'm', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}}}]
    text = json.dumps(doc).encode()
    text += b' ' * (-len(text) % 4)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack('<III', 0x46546C67, 2, 20 + len(text)) + struct.pack('<II', len(text), 0x4E4F534A) + text)


PACKED = 'compress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\n'


def make_png(path, w, h, note=PACKED):
    """note는 옆에 두는 .import의 설정. None이면 두지 않는다."""
    path.parent.mkdir(parents=True, exist_ok=True)
    if note is not None:
        import_note(path).write_text(note, encoding='utf8')
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + struct.pack('>I', 13) + b'IHDR' + struct.pack('>II', w, h) + bytes([8, 2, 0, 0, 0]))


def self_test():
    fails = []

    def expect(label, budget, build, *words):
        """words가 없으면 예산 안이어야 하고, 있으면 그 말이 든 넘은 것이 꼭 그만큼 있어야 한다."""
        with tempfile.TemporaryDirectory() as folder:
            home = pathlib.Path(folder).resolve()
            build(home)
            check = Check(home, budget)
            good = len(check.over) == len(words) and all(any(w in o for o in check.over) for w in words)
            print(('통과' if good else '실패') + f'  {label}')
            if not good:
                fails.append(label)
                print(*(f'        {o}' for o in check.over or ['넘은 것이 없다']), sep='\n')
            return check

    real = json.loads((KIT / 'budget.json').read_text(encoding='utf8'))
    base = {**real, 'places': [], 'exceptions': []}
    model = lambda parts, **more: lambda home: make_glb(home / 'x/models/thing.glb', parts, **more)
    pair = lambda a, b: {'thing_LOD0': a, 'thing_LOD1': b}

    expect('작은 소품은 LOD1이 없어도 된다', base, model({'thing_LOD0': 500}))
    expect('손에 드는 소품의 한도까지', base, model(pair(1500, 600)))
    expect('손에 드는 소품의 한도를 하나 넘으면 걸린다', base, model(pair(1501, 600)), 'LOD0 세모 1,501개')
    expect('같은 세모 수도 가구면 된다', base, model(pair(2500, 1000), size=1.2))
    expect('세모 1만 개는 가구여도 걸린다', base, model(pair(10000, 3000), size=1.2), 'LOD0 세모 10,000개')
    expect('이름에 LOD가 없는 1만 개도 걸린다', base, model({'Cube': 10000}), 'LOD0 세모 10,000개', 'LOD1이 없다')
    expect('1만 개를 노드 여럿으로 나눠도 걸린다', base, model({f'part{i}': 1000 for i in range(10)}, size=1.2), 'LOD0 세모 10,000개', 'LOD1이 없다')
    expect('500개를 넘고 LOD1이 없으면 걸린다', base, model({'thing_LOD0': 501}), 'LOD1이 없다')
    expect('LOD1이 45%를 넘으면 걸린다', base, model(pair(1000, 451)), 'LOD1이 LOD0의 45.1%')
    expect('늘 그리는 조각은 LOD1에도 센다', base, model({**pair(800, 300), 'screen': 200}), 'LOD1이 LOD0의 50.0%')
    expect('LOD1만 있으면 걸린다', base, model({'thing_LOD1': 40}), 'LOD0에 그릴 것이 없다')
    expect('LOD2에 무거운 것을 숨겨도 걸린다', base, model({'thing_LOD0': 100, 'thing_LOD2': 9000}), 'LOD는 0과 1만 둔다(thing_LOD2)')

    def broken(home):
        (home / 'x/models').mkdir(parents=True)
        (home / 'x/models/thing.glb').write_bytes(b'glTF' + bytes(4))
    expect('깨진 GLB는 멈추지 않고 알린다', base, broken, 'GLB가 아니다')

    def looped(home):
        make_glb(home / 'x/models/thing.glb', {'a': 10}, loop=True)
    expect('노드가 돌고 도는 GLB도 멈추지 않고 알린다', base, looped, 'GLB를 읽지 못한다(RecursionError')

    def pictured(w, h, images=('../textures/thing_albedo.png',), note=PACKED, **more):
        def build(home):
            make_png(home / 'x/textures/thing_albedo.png', w, h, note)
            make_png(home / 'x/textures/other_normal.png', 64, 64)
            make_glb(home / 'x/models/thing.glb', {'thing_LOD0': 100}, images, **more)
        return build
    expect('2048 그림 한 장까지', base, pictured(2048, 2048))
    expect('길어도 넓이가 같으면 된다', base, pictured(4096, 1024))
    expect('4096 그림은 걸린다', base, pictured(4096, 4096), 'x/textures/thing_albedo.png: 그림이 4096×4096')
    expect('가리키는 그림이 없으면 걸린다', base, pictured(64, 64, ('../textures/none.png',)), '그림이 없다')
    two = {'name': 'm', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}}, 'normalTexture': {'index': 1}}
    expect('재질 하나가 두 벌을 쓰면 걸린다', base, pictured(64, 64, ('../textures/thing_albedo.png', '../textures/other_normal.png'), material=two), '2벌')

    expect('GLB가 품은 그림은 걸린다', base, pictured(64, 64, ('data:image/png;base64,AAAA',)), '그림을 GLB 안에 품고 있다(그림 0)')
    expect('.import가 없는 그림은 걸린다', base, pictured(64, 64, note=None), 'x/textures/thing_albedo.png: .import가 없다')

    def strays(home):
        for name in ('textures/a.webp', 'textures/b.exr', 'textures/c.TGA'):
            make_png(home / 'x' / name, 64, 64)
    expect('크기를 모르는 형식은 textures에 두지 못한다', base, strays, 'x/textures/a.webp: 크기를 알 수 없는', 'x/textures/b.exr: ', 'x/textures/c.TGA: ')
    expect('textures 밖의 4096 그림도 걸린다', base, lambda home: make_png(home / 'x/big.png', 4096, 4096), 'x/big.png: 그림이 4096×4096')
    expect('모델이 없는 묶음의 4096 그림도 걸린다', base, lambda home: make_png(home / 'cafe/textures/big.png', 4096, 4096), 'cafe/textures/big.png: 그림이 4096×4096')

    def shop(home):
        make_png(home / 'outfits/tee/thumb.webp', 64, 64)
        make_png(home / 'outfits/tee/tee_albedo.png', 64, 64)
    check = expect('장소에 없는 그림은 넘은 것이 아니어도 이름을 알린다', base, shop)
    if sorted(p.name for p in check.loose) != ['tee_albedo.png', 'thumb.webp']:
        fails.append('세지 않은 그림의 이름')

    pardon = {**base, 'exceptions': [{'prop': 'x/thing', 'lod0': 1600, 'lod1_ratio': 0.5, 'why': '시험', 'fix': '줄인다'}]}
    check = expect('봐주기로 한 것은 빚으로만 남는다', pardon, model(pair(1600, 800)))
    if len(check.debts) != 1:
        fails.append('빚의 수')
    expect('봐주기로 한 것보다 나빠지면 걸린다', pardon, model(pair(1601, 800)), '한도 1,600개')
    check = expect('다 갚은 빚은 지우라고 알린다', pardon, model(pair(1000, 300)))
    if len(check.notes) < 2 or check.debts:
        fails.append('갚은 빚의 알림')

    room = {'name': '방', 'packs': ['x'], 'texture_vram_mb': 6, 'layers': [{'name': '가구', 'read': 'room', 'file': 'x/layout.json', 'lod0': 1000}]}

    def furnished(times, picture=2048, note=PACKED):
        def build(home):
            pictured(picture, picture, note=note)(home)
            make_glb(home / 'x/models/blind_slat.glb', {'blind_slat_LOD0': 10})
            (home / 'x/layout.json').write_text(json.dumps({'props': [{'prop': 'thing'}] * times, 'slats': [{'count': 10}]}), encoding='utf8')
        return build
    placed = {**base, 'places': [room]}
    expect('배치표대로 여러 번 센 합계까지', placed, furnished(9))
    expect('합계를 넘으면 걸린다', placed, furnished(10), '방 가구: 세모 1,100개')

    expect('.import가 없으면 압축하지 않은 크기로 센다', placed, furnished(9, note=None), 'thing_albedo.png: .import가 없다. Godot 기본값(압축 없음)으로 들어와 VRAM 16.0MB', '방 그림: VRAM 16.0MB')
    expect('압축하지 않는 설정이어도 네 배로 세어 걸린다', placed, furnished(9, note='compress/mode=0\nmipmaps/generate=false\n'), '방 그림: VRAM 16.0MB')
    check = expect('가져올 때 줄이는 그림은 줄인 크기로 셈한다', {**placed, 'texture': {'side': 4096}}, furnished(9, 4096, PACKED + 'process/size_limit=2048\n'))
    if '5.3MB' not in check.sums[-1]:
        fails.append('줄인 그림의 VRAM')

    def outside(home):
        furnished(9)(home)
        make_png(home / 'x/cover.png', 1024, 1024)
        make_png(home / 'shared/textures/shared_albedo.png', 1024, 1024)
        make_glb(home / 'x/models/other.glb', {'other_LOD0': 10}, ('../../shared/textures/shared_albedo.png',))
    expect('textures 밖의 그림과 다른 묶음에서 빌린 그림도 장소의 합계에 든다', placed, outside, '방 그림: VRAM 8.0MB')
    expect('장소의 묶음에는 크기를 모르는 그림을 두지 못한다', placed, lambda home: (furnished(9)(home), make_png(home / 'x/sky.hdr', 64, 64)), 'x/sky.hdr: 크기를 알 수 없는')

    def lost(home):
        furnished(9)(home)
        (home / 'x/models/thing.glb').unlink()
    expect('배치표의 모델이 없으면 걸린다', placed, lost, '모델 1개가 없다(x/thing)')

    print(f'\n시험 실패 {len(fails)}개: {", ".join(fails)}' if fails else '\n시험을 모두 통과했다')
    return 1 if fails else 0


def main():
    for out in (sys.stdout, sys.stderr):  # 윈도우의 기본 글자표로는 한글과 ×를 적지 못한다
        out.reconfigure(encoding='utf-8')
    ask = argparse.ArgumentParser(description='에셋의 세모 수와 그림 크기가 예산 안인지 본다')
    ask.add_argument('--assets', type=pathlib.Path, default=ASSETS, help='에셋 묶음들이 든 폴더(기본: godot/assets)')
    ask.add_argument('--budget', type=pathlib.Path, default=KIT / 'budget.json')
    ask.add_argument('--all', action='store_true', help='모델마다 세모 수를 모두 적는다')
    ask.add_argument('--strict', action='store_true', help='갚기로 한 빚도 넘은 것으로 센다')
    ask.add_argument('--self-test', action='store_true', help='이 스크립트를 시험한다')
    args = ask.parse_args()
    if args.self_test:
        return self_test()
    if not args.assets.is_dir():
        ask.error(f'에셋 폴더가 없다: {args.assets}')
    return Check(args.assets.resolve(), json.loads(args.budget.read_text(encoding='utf8'))).report(args.all, args.strict)


if __name__ == '__main__':
    sys.exit(main())
