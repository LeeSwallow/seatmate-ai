"""블렌더가 뽑은 GLB에 VRM 1.0 정보를 넣는다: 사람 뼈, 표정, 시선, 흔들리는 뼈, 만화풍 재질, 이용 조건."""
import json
import struct


def read(path):
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    doc = json.loads(b[20:20 + n])
    return doc, b[20 + n + 8:]


def write(path, doc, blob):
    j = json.dumps(doc, ensure_ascii=False, separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    blob += b'\0' * (-len(blob) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(j) + 8 + len(blob)))
        f.write(struct.pack('<I4s', len(j), b'JSON') + j)
        f.write(struct.pack('<I4s', len(blob), b'BIN\0') + blob)


def srgb(h):
    c = [int(h.lstrip('#')[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


# 하린의 재질과 같은 값을 쓴다. 그늘 색이 다르면 한 화면에서 붙여 넣은 것처럼 보인다
KINDS = {
    'skin': dict(shade='f1c8c4', outline=0.0007, line='4a2a2c'),
    'cloth': dict(shade='c9bcc6', outline=0.0008, line='33262c'),
    'dark': dict(shade='a9a3b8', outline=0.0008, line='15121a'),
    'hair': dict(shade='b9b2cc', outline=0.0008, line='14121c'),
    'face': dict(shade='f1c8c4', outline=0.0, line='000000'),
    'eye': dict(shade='f2ecf0', outline=0.0, line='000000'),
    'metal': dict(shade='a9a3b8', outline=0.0, line='000000'),
}


def mtoon(kind, tex):
    k = KINDS[kind]
    out = {
        'specVersion': '1.0', 'transparentWithZWrite': False, 'renderQueueOffsetNumber': 0,
        'shadeColorFactor': srgb(k['shade']), 'shadingShiftFactor': -0.05, 'shadingToonyFactor': 0.9,
        'giEqualizationFactor': 0.9, 'matcapFactor': [0, 0, 0], 'parametricRimColorFactor': [0, 0, 0],
        'rimLightingMixFactor': 1, 'parametricRimFresnelPowerFactor': 5, 'parametricRimLiftFactor': 0,
        'outlineWidthMode': 'worldCoordinates' if k['outline'] else 'none', 'outlineWidthFactor': k['outline'],
        'outlineColorFactor': srgb(k['line']), 'outlineLightingMixFactor': 1,
        'uvAnimationScrollXSpeedFactor': 0, 'uvAnimationScrollYSpeedFactor': 0, 'uvAnimationRotationSpeedFactor': 0,
    }
    if tex is not None:
        out['shadeMultiplyTexture'] = {'index': tex}
    return out


def _targets(m):
    return m.get('extras', {}).get('targetNames') or m['primitives'][0]['extras']['targetNames']


def _places(doc):
    """마디마다 놓인 자리와 돌아간 각도(가만히 선 자세)."""
    import numpy as np

    def turn(q):
        x, y, z, w = q
        return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    at, rot = {}, {}

    def walk(i, p, r):
        n = doc['nodes'][i]
        at[i] = p + r @ np.array(n.get('translation', [0, 0, 0]), float)
        rot[i] = r @ turn(n.get('rotation', [0, 0, 0, 1]))
        for c in n.get('children', []):
            walk(c, at[i], rot[i])
    for i in doc['scenes'][0]['nodes']:
        walk(i, np.zeros(3), np.eye(3))
    return at, rot


def _clear(doc, cols, chains):
    """가만히 있을 때부터 닿아 있는 부딪힘 구슬은 머리카락을 이상하게 밀어낸다. 닿지 않을 만큼 줄인다."""
    import numpy as np
    at, rot = _places(doc)
    pts = [(at[i], r) for chain in chains for i, r in chain]
    out = []
    for c in cols:
        shape = next(iter(c['shape'].values()))
        o, r = at[c['node']], rot[c['node']]
        a = o + r @ np.array(shape['offset'], float)
        b = o + r @ np.array(shape.get('tail', shape['offset']), float)
        for p, hit in pts:
            t = np.clip(np.dot(p - a, b - a) / max(np.dot(b - a, b - a), 1e-9), 0, 1)
            shape['radius'] = min(shape['radius'], float(np.linalg.norm(p - (a + (b - a) * t))) - hit - 0.001)
        out.append(shape['radius'])
    return out


def finish(path, base_path, out_path, person, springs, kinds):
    """springs: [{name, joints:[(뼈, {반지름 등})], groups:[...]}]. kinds: 재질 이름 -> KINDS의 이름."""
    doc, blob = read(path)
    base, _ = read(base_path)
    bn = [n.get('name') for n in base['nodes']]
    node = {n.get('name'): i for i, n in enumerate(doc['nodes'])}
    human = {k: {'node': node[bn[v['node']]]} for k, v in base['extensions']['VRMC_vrm']['humanoid']['humanBones'].items()}
    # 표정
    fi = node['Face']
    names = [n.split('.')[-1] for n in doc['meshes'][doc['nodes'][fi]['mesh']]['extras']['targetNames']]
    bnames = [n.split('.')[-1] for n in _targets(next(m for m in base['meshes'] if m['name'] == 'Face'))]
    ex = {}
    for k, e in base['extensions']['VRMC_vrm']['expressions']['preset'].items():
        e = json.loads(json.dumps(e))
        for b in e.get('morphTargetBinds', []):
            b['node'] = fi
            b['index'] = names.index(bnames[b['index']])
        ex[k] = e
    look = dict(base['extensions']['VRMC_vrm']['lookAt'])
    look['offsetFromHeadBone'] = [0, 0.06, 0.03]
    meta = {
        'name': person['name'], 'version': person.get('version', '1'),
        'authors': ['SeatMate AI (modified)', 'pixiv Inc. (base model)'],
        'copyrightInformation': '(c) 2022 pixiv Inc. VRM1_Constraint_Twist_Sample, modified for SeatMate AI',
        'references': ['https://github.com/vrm-c/vrm-specification/tree/master/samples/VRM1_Constraint_Twist_Sample'],
        'licenseUrl': 'https://vrm.dev/licenses/1.0/',
        # 바탕의 조건보다 느슨하게 할 수 없다. 그대로 두거나 더 좁힌다(VRM Public License 1.0 3(b)(2))
        'avatarPermission': 'everyone', 'allowExcessivelyViolentUsage': False, 'allowExcessivelySexualUsage': False,
        'commercialUsage': 'corporation', 'allowPoliticalOrReligiousUsage': False, 'allowAntisocialOrHateUsage': False,
        'creditNotation': 'unnecessary', 'allowRedistribution': True, 'modification': 'allowModificationRedistribution',
    }
    meshes = [i for i, n in enumerate(doc['nodes']) if 'mesh' in n]
    ext = doc.setdefault('extensions', {})
    ext['VRMC_vrm'] = {'specVersion': '1.0', 'meta': meta, 'humanoid': {'humanBones': human},
                       'firstPerson': {'meshAnnotations': [{'node': i, 'type': 'auto'} for i in meshes]},
                       'expressions': {'preset': ex}, 'lookAt': look}
    # 부딪히는 자리: 바탕의 것을 쓰되 겉옷 두께만큼 키운다
    sb = base['extensions']['VRMC_springBone']
    cols, use = [], {}
    for c in sb['colliders']:
        n = bn[c['node']]
        if n not in node or 'Leg' in n:
            continue
        c = json.loads(json.dumps(c))
        c['node'] = node[n]
        for s in c['shape'].values():
            if any(k in n for k in ('Chest', 'Spine', 'UpperArm')):
                s['radius'] += person.get('cloth', 0.012)
        use.setdefault('head' if 'Head' in n else 'trunk' if any(k in n for k in ('Spine', 'Chest')) else 'arms', []).append(len(cols))
        cols.append(c)
    small = [i for i, r in enumerate(_clear(doc, cols, [[(node[b], p.get('hitRadius', 0)) for b, p in s['joints'][1:]] for s in springs])) if r < 0.02]
    use = {k: [i for i in v if i not in small] for k, v in use.items()}
    for i in small:
        cols[i]['shape'][next(iter(cols[i]['shape']))]['radius'] = 0.001
    groups = [{'name': k, 'colliders': v} for k, v in use.items()]
    ext['VRMC_springBone'] = {'specVersion': '1.0', 'colliders': cols, 'colliderGroups': groups, 'springs': [
        {'name': s['name'], 'joints': [dict({'node': node[b]}, **p) for b, p in s['joints']],
         'colliderGroups': [i for i, g in enumerate(groups) if g['name'] in s.get('groups', ('trunk',))]} for s in springs]}
    # 비틀림을 나눠 맡는 뼈
    used = {'VRMC_vrm', 'VRMC_springBone', 'VRMC_materials_mtoon'}
    for n in base['nodes']:
        c = n.get('extensions', {}).get('VRMC_node_constraint')
        if not c or n['name'] not in node:
            continue
        c = json.loads(json.dumps(c))
        kind = next(iter(c['constraint']))
        src = bn[c['constraint'][kind]['source']]
        if src in node:
            c['constraint'][kind]['source'] = node[src]
            doc['nodes'][node[n['name']]].setdefault('extensions', {})['VRMC_node_constraint'] = c
            used.add('VRMC_node_constraint')
    for m in doc['materials']:
        pbr = m.setdefault('pbrMetallicRoughness', {})
        t = pbr.get('baseColorTexture', {}).get('index')
        kind = next((v for k, v in kinds.items() if m['name'].startswith(k)), 'cloth')
        x = mtoon(kind, t)
        m.setdefault('extensions', {})['VRMC_materials_mtoon'] = x
        for k in list(m['extensions']):
            if k.startswith('KHR_materials'):
                del m['extensions'][k]
        m['doubleSided'] = kind not in ('eye',)
        m.pop('emissiveTexture', None)
        m.pop('emissiveFactor', None)
        pbr['metallicFactor'], pbr['roughnessFactor'] = 0, 0.9
        pbr.pop('metallicRoughnessTexture', None)
    doc['extensionsUsed'] = sorted(used)
    doc.pop('extensionsRequired', None)
    write(out_path, doc, blob)
    tris = sum(doc['accessors'][p['indices']]['count'] // 3 for m in doc['meshes'] for p in m['primitives'])
    return {'tris': tris, 'bones': len(doc['skins'][0]['joints']), 'materials': len(doc['materials']), 'bytes': len(blob),
            'images': [i.get('name') for i in doc.get('images', [])]}
