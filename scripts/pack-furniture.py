"""SereinArt 'Bedroom Furniture' 무료판(CC0)에서 쓸 가구만 골라 public/furniture.glb 하나로 묶는다.
https://sereinart.itch.io/bedroom-furniture

    python3 -I scripts/pack-furniture.py FreeBedroomProps.zip public/furniture.glb

가구의 질감은 단색 두세 가지뿐이라 그림 대신 면의 종류(body, top)로 나눠 담고, 색은 앱에서 입힌다.
그래서 52MB가 수백 KB로 줄고, 장소마다 다른 색으로 칠할 수 있다. Pillow가 필요하다.
"""
import io, json, struct, sys, zipfile
from PIL import Image

# 가져올 가구와 앱에서 부르는 이름
MODELS = {'Dresser': 'dresser', 'BedsideTable': 'table', 'WallShelf': 'shelf', 'Rug': 'rug', 'TableTopFrame': 'frame', 'TableTopFrameSmall': 'frameSmall', 'Frame2': 'picture'}
PICTURE = 320  # 액자 그림의 긴 변(픽셀)


def read(data):
    size = struct.unpack('<I', data[12:16])[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def array(doc, blob, index):
    a = doc['accessors'][index]
    v = doc['bufferViews'][a['bufferView']]
    kind = {5121: ('B', 1), 5123: ('H', 2), 5125: ('I', 4), 5126: ('f', 4)}[a['componentType']]
    width = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    step = v.get('byteStride', kind[1] * width)
    start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    rows = [struct.unpack_from(f'<{width}{kind[0]}', blob, start + i * step) for i in range(a['count'])]
    return [r[0] for r in rows] if width == 1 else rows


def image(doc, blob, material):
    texture = material.get('pbrMetallicRoughness', {}).get('baseColorTexture')
    if not texture:
        return None
    v = doc['bufferViews'][doc['images'][doc['textures'][texture['index']]['source']]['bufferView']]
    start = v.get('byteOffset', 0)
    return Image.open(io.BytesIO(blob[start:start + v['byteLength']])).convert('RGB')


out = {'asset': {'version': '2.0', 'generator': 'pack-furniture', 'copyright': 'SereinArt, CC0 1.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [],
       'materials': [{'name': 'body'}, {'name': 'top'}], 'accessors': [], 'bufferViews': [], 'buffers': [], 'images': [], 'textures': []}
pool = bytearray()


def view(data, target=None):
    while len(pool) % 4:
        pool.append(0)
    out['bufferViews'].append({'buffer': 0, 'byteOffset': len(pool), 'byteLength': len(data), **({'target': target} if target else {})})
    pool.extend(data)
    return len(out['bufferViews']) - 1


def accessor(rows, kind):
    flat = [x for r in rows for x in (r if isinstance(r, tuple) else (r,))]
    code, component = ('H', 5123) if kind == 'SCALAR' else ('f', 5126)
    made = {'bufferView': view(struct.pack(f'<{len(flat)}{code}', *flat), 34963 if kind == 'SCALAR' else 34962), 'componentType': component, 'count': len(rows), 'type': kind}
    if kind == 'VEC3':
        made['min'], made['max'] = [min(c) for c in zip(*rows)], [max(c) for c in zip(*rows)]
    out['accessors'].append(made)
    return len(out['accessors']) - 1


def primitive(points, normals, uvs, triangles, material, with_uv):
    """쓰는 꼭짓점만 남겨 면 묶음 하나를 만든다."""
    order = {}
    index = [order.setdefault(i, len(order)) for t in triangles for i in t]
    keep = list(order)
    attributes = {'POSITION': accessor([points[i] for i in keep], 'VEC3'), 'NORMAL': accessor([normals[i] for i in keep], 'VEC3')}
    if with_uv:
        attributes['TEXCOORD_0'] = accessor([uvs[i] for i in keep], 'VEC2')
    return {'attributes': attributes, 'indices': accessor(index, 'SCALAR'), 'material': material}


archive = zipfile.ZipFile(sys.argv[1])
for source, name in MODELS.items():
    doc, blob = read(archive.read(f'FreeBedroomProps/Assets/GLTF/{source}.glb'))
    parts = []
    for p in (p for m in doc['meshes'] for p in m['primitives']):
        points, normals = array(doc, blob, p['attributes']['POSITION']), array(doc, blob, p['attributes']['NORMAL'])
        uvs = array(doc, blob, p['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in p['attributes'] else [(0, 0)] * len(points)
        index = array(doc, blob, p['indices'])
        triangles = [tuple(index[i:i + 3]) for i in range(0, len(index), 3)]
        picture = image(doc, blob, doc['materials'][p['material']])
        if 'Picture' in doc['materials'][p['material']]['name'] and p['material'] > 0:
            picture.thumbnail((PICTURE, PICTURE))
            data = io.BytesIO()
            picture.save(data, 'JPEG', quality=84, optimize=True)
            out['images'].append({'bufferView': view(data.getvalue()), 'mimeType': 'image/jpeg'})
            out['textures'].append({'source': len(out['images']) - 1})
            out['materials'].append({'name': 'picture', 'pbrMetallicRoughness': {'baseColorTexture': {'index': len(out['textures']) - 1}}})
            parts.append(primitive(points, normals, uvs, triangles, len(out['materials']) - 1, True))
            continue
        groups = [[], []]
        for t in triangles:
            top = False
            if picture and source in ('Dresser', 'BedsideTable', 'WallShelf'):
                u, v = (sum(uvs[i][k] for i in t) / 3 % 1 for k in (0, 1))
                r, g, b = picture.getpixel((int(u * (picture.width - 1)), int(v * (picture.height - 1))))
                top = b > 170  # 크림색으로 칠한 상판과 손잡이
            groups[top].append(t)
        parts += [primitive(points, normals, uvs, g, slot, False) for slot, g in enumerate(groups) if g]
    out['meshes'].append({'name': name, 'primitives': parts})
    out['nodes'].append({'name': name, 'mesh': len(out['meshes']) - 1})
    out['scenes'][0]['nodes'].append(len(out['nodes']) - 1)
    print(name, [(out['materials'][p['material']]['name'], out['accessors'][p['indices']]['count'] // 3) for p in parts])

while len(pool) % 4:
    pool.append(0)
out['buffers'] = [{'byteLength': len(pool)}]
text = json.dumps(out, separators=(',', ':')).encode()
text += b' ' * (-len(text) % 4)
with open(sys.argv[2], 'wb') as f:
    f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(pool)) + struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(pool), b'BIN\0') + pool)
print(f'{(28 + len(text) + len(pool)) / 1024:.0f} KB')
