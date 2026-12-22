"""고도의 가져오기 설정을 맞춘다. 한 번 가져온 뒤에 돌리고, 다시 가져오면 된다.

    python import_rules.py            설정을 고친다
    godot --headless --path <프로젝트> --import

그림은 VRAM 압축(색과 ORM은 BC7, 법선은 BC5)과 밉맵을 쓴다. 모델은 LOD를 직접 만들었으므로 고도가 또 만들지 않게 한다.
"""
import pathlib
import re

HOME = pathlib.Path(__file__).resolve().parents[3] / 'assets' / 'christmas'

TEXTURE = {'compress/mode': '2', 'compress/high_quality': 'true', 'mipmaps/generate': 'true', 'detect_3d/compress_to': '0', 'compress/normal_map': '2'}
SCENE = {'meshes/generate_lods': 'false', 'meshes/create_shadow_meshes': 'true', 'animation/import': 'false', 'meshes/light_baking': '0'}


def rules(path):
    if path.name.endswith('.glb.import'):
        return SCENE
    out = dict(TEXTURE)
    if '_normal.' in path.name:
        out |= {'compress/normal_map': '1', 'compress/high_quality': 'false'}
    if path.name.startswith('xmas_frost'):
        out |= {'process/fix_alpha_border': 'false', 'process/premult_alpha': 'false'}
    return out


changed = 0
for path in [*HOME.glob('textures/*.import'), *HOME.glob('models/*.import')]:
    text = old = path.read_text(encoding='utf8')
    for name, value in rules(path).items():
        text = re.sub(rf'^{re.escape(name)}=.*$', f'{name}={value}', text, flags=re.M)
    if text != old:
        path.write_text(text, encoding='utf8', newline='\n')
        changed += 1
print(f'{changed}개를 고쳤다')
