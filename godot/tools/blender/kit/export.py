"""GLB로 내보내기. 그림은 GLB 안에 넣지 않고 바깥 파일을 가리키게 해서, 여러 모델이 그림 한 벌을 나눠 쓴다."""
import json
import os
import struct

import bpy

from .core import log


def tri_count(o):
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles)


def export_glb(path, objects, material=None, textures=None, emission=False):
    """material: 재질 이름, textures: GLB에서 본 그림의 앞부분 경로(예: '../textures/campus_table')"""
    if material:
        m = bpy.data.materials.get(material) or bpy.data.materials.new(material)
        for o in objects:
            o.data.materials.clear()
            o.data.materials.append(m)
    for o in objects:
        for name in [a.name for a in o.data.attributes if a.name in ('part', 'edge', 'lp', 'seed', 'gz', 'host')]:
            o.data.attributes.remove(o.data.attributes[name])
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
                              export_animations=False, export_materials='EXPORT', export_tangents=False, export_extras=False)
    if textures:
        _outside_textures(path, {material: (textures, emission)})
    log(f'{os.path.basename(path)}: ' + ', '.join(f'{o.name} {tri_count(o)}' for o in objects))


def _outside_textures(path, table):
    with open(path, 'rb') as f:
        data = f.read()
    size = struct.unpack('<I', data[12:16])[0]
    doc = json.loads(data[20:20 + size])
    rest = data[20 + size:]
    doc['images'], doc['textures'] = [], []
    doc['samplers'] = [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}]

    def texture(uri):
        doc['images'].append({'uri': uri, 'name': os.path.splitext(os.path.basename(uri))[0]})
        doc['textures'].append({'source': len(doc['images']) - 1, 'sampler': 0})
        return {'index': len(doc['textures']) - 1}
    for i, m in enumerate(doc.get('materials', [])):
        if m['name'] not in table:
            continue
        stem, emission = table[m['name']]
        orm = texture(f'{stem}_orm.png')
        doc['materials'][i] = {
            'name': m['name'],
            'pbrMetallicRoughness': {'baseColorTexture': texture(f'{stem}_albedo.png'), 'metallicRoughnessTexture': dict(orm), 'metallicFactor': 1, 'roughnessFactor': 1},
            'normalTexture': texture(f'{stem}_normal.png'), 'occlusionTexture': dict(orm),
        }
        if emission:
            doc['materials'][i].update(emissiveTexture=texture(f'{stem}_emission.png'), emissiveFactor=[1, 1, 1])
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(text) + len(rest)))
        f.write(struct.pack('<II', len(text), 0x4E4F534A))
        f.write(text)
        f.write(rest)
