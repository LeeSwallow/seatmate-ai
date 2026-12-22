"""구운 결과를 Godot이 바로 읽게 묶는다. 표준 라이브러리만 쓴다. python pack.py

- catalog.json: 물건 목록(파일, 재질, 크기, 삼각형 수). build/*.json에서 모은다
- materials/*.tres: 재질. 이미 있어도 다시 쓴다(값은 아래 MATERIALS에서 고친다)
- textures/desk_screen_*.png: 화면에 처음 보이는 그림
- textures/*.png.import: 압축 방법. 값이 다를 때만 다시 쓴다
"""
import json
import shutil
from pathlib import Path

import spec as S

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2] / 'assets' / 'desk'

# 물건마다 목록에 덧붙일 것. ground_mm은 책상에 닿는 바닥의 (가로, 높이, 세로)
EXTRA = {
    'tablet': {'ground_mm': [S.BASE_W, S.BASE_T + S.KEY_H, S.BASE_D], 'foot_center': [0.0, 0.0065]},
    'office_monitor': {'ground_mm': [220.0, 6.0, 170.0], 'foot_center': [0.0, 0.004]},
    'office_lamp': {'ground_mm': [144.0, 28.0, 144.0], 'foot_center': [0.0, 0.0], 'round': True},
    'office_mug': {'ground_mm': [70.0, 87.0, 70.0], 'foot_center': [0.0, 0.0], 'round': True},
    'cup_takeaway': {'ground_mm': [59.0, 128.0, 59.0], 'round': True},
    'can_tangerine': {'ground_mm': [46.0, 104.0, 46.0], 'round': True},
    'can_redbean': {'ground_mm': [46.0, 104.0, 46.0], 'round': True},
    'pen_cup': {'ground_mm': [68.0, 90.0, 68.0], 'foot_center': [0.0, 0.0], 'round': True},
    'office_mouse': {'round': True},
    'bag_hook': {'no_ground': True},
    # 종이는 얇아서, 학생증은 줄이 가늘어서 네모난 그늘이 어색하다
    'thesis_page': {'no_ground': True}, 'handout': {'no_ground': True}, 'student_id': {'no_ground': True},
    'sticky_yellow': {'no_ground': True}, 'sticky_coral': {'no_ground': True}, 'sticky_mint': {'no_ground': True}, 'desk_mat': {'no_ground': True},
    'pencil_case': {'ground_mm': [196.0, 44.0, 50.0], 'foot_center': [0.0, 0.0]},
}

MATERIALS = {
    'desk_tablet_mine': {'albedo': 'desk_tablet_mine_albedo', 'maps': 'desk_tablet'},
    'desk_tablet_harin': {'albedo': 'desk_tablet_harin_albedo', 'maps': 'desk_tablet'},
    'desk_paper': {'albedo': 'desk_paper_albedo', 'maps': 'desk_paper'},
    'desk_paper_double': {'albedo': 'desk_paper_albedo', 'maps': 'desk_paper', 'double': True},
    'desk_props': {'albedo': 'desk_props_albedo', 'maps': 'desk_props'},
    'desk_office': {'albedo': 'desk_office_albedo', 'maps': 'desk_office'},
}
SCREENS = ('mine', 'harin', 'office', 'phone')
HALF = {'desk_tablet_harin_albedo': 1024}  # 멀리서만 보는 것은 절반 크기로 들인다

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/desk/textures/{name}.png"

[params]

compress/mode=2
compress/high_quality={bc7}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode={rough}
roughness/src_normal="{src}"
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit={limit}
detect_3d/compress_to=0
"""


def material(name, info):
    paths = [info['albedo'], f"{info['maps']}_orm", f"{info['maps']}_normal"]
    refs = '\n'.join(f'[ext_resource type="Texture2D" path="../textures/{p}.png" id="{i}"]' for i, p in enumerate(paths, 1))
    double = 'cull_mode = 2\n' if info.get('double') else ''
    return f"""[gd_resource type="ORMMaterial3D" load_steps=4 format=3]

{refs}

[resource]
resource_name = "{name}"
{double}albedo_texture = ExtResource("1")
orm_texture = ExtResource("2")
normal_enabled = true
normal_texture = ExtResource("3")
ao_enabled = true
ao_light_affect = 0.2
texture_filter = 5
"""


def write(path, text):
    if path.exists() and path.read_text(encoding='utf8') == text:
        return
    path.write_text(text, encoding='utf8', newline='\n')
    print('씀', path.relative_to(OUT))


def imports(folder):
    for png in sorted(folder.glob('*.png')):
        name = png.stem
        normal = name.endswith('_normal')
        orm = name.endswith('_orm')
        maps = name[:-4]
        want = IMPORT.format(name=name, bc7='false' if normal else 'true', normal=1 if normal else 2, rough=3 if orm else 1, src=f'res://assets/desk/textures/{maps}_normal.png' if orm else '', limit=HALF.get(name, 0))
        path = folder / f'{name}.png.import'
        keys = [x for x in want.splitlines() if x.startswith(('compress/mode', 'compress/high_quality=', 'compress/normal_map', 'process/size_limit', 'roughness/', 'mipmaps/generate', 'detect_3d'))]
        have = path.read_text(encoding='utf8').splitlines() if path.exists() else []
        if not all(k in have for k in keys):
            path.write_text(want, encoding='utf8', newline='\n')
            print('씀', path.relative_to(OUT))


def main():
    props = {}
    for name in S.ATLASES:
        file = HERE / 'build' / f'{name}.json'
        if file.exists():
            props.update(json.loads(file.read_text(encoding='utf8')))
    for name, more in EXTRA.items():
        if name in props:
            props[name].update(more)
    catalog = {
        'about': '책상 물건 목록. tools/blender/desk/pack.py가 쓴다. 손으로 고치지 말 것. 크기는 mm, foot_center는 원점에서 바닥 가운데까지(m), tris는 [LOD0, LOD1]',
        'tablet': {
            'screen_m': [S.SCREEN_W / 1000, S.SCREEN_H / 1000], 'body_m': [S.BODY_W / 1000, S.BODY_H / 1000, S.BODY_T / 1000],
            'lean_stand': S.LEAN, 'rise_write': round(S.WRITE, 1), 'crease_m': S.CREASE / 1000, 'leg_m': S.LEG / 1000,
            'gap_stand_m': round(S.GAP_STAND / 1000, 5), 'gap_write_m': S.GAP_WRITE / 1000,
        },
        'props': dict(sorted(props.items())),
    }
    (OUT / 'materials').mkdir(parents=True, exist_ok=True)
    (OUT / 'textures').mkdir(parents=True, exist_ok=True)
    write(OUT / 'catalog.json', json.dumps(catalog, ensure_ascii=False, indent=1))
    for name, info in MATERIALS.items():
        write(OUT / 'materials' / f'{name}.tres', material(name, info))
    for name in SCREENS:
        shutil.copyfile(HERE / 'build' / 'art' / f'screen_{name}.png', OUT / 'textures' / f'desk_screen_{name}.png')
    imports(OUT / 'textures')
    print('물건', len(props), '삼각형', sum(p['tris'][0] for p in props.values()), '->', sum(p['tris'][1] for p in props.values()))


if __name__ == '__main__':
    main()
