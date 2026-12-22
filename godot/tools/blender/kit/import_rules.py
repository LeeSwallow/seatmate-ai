"""Godot의 가져오기 설정(.import)을 에셋 묶음에 맞춘다. 표준 라이브러리만 쓴다.

    godot --headless --path <프로젝트> --import        묶음을 res://assets/<묶음>으로 연결하고 한 번 가져온다
    python import_rules.py ../../../assets/campus      설정을 고친다. 묶음을 여러 개 적어도 된다
    godot --headless --path <프로젝트> --import        고친 설정으로 다시 가져온다
    python import_rules.py --check ../../../assets/campus ...   고치지 않고 보기만 한다. 틀린 것이 있으면 1로 끝난다

.import는 저장소에 함께 넣는다. 빠지면 받는 사람마다 Godot의 기본값(압축 없음, 밉맵 없음)으로 들어가 멀리서 그림이 자글거리고 VRAM을 더 쓴다.
res://assets가 아닌 자리에 연결하고 가져오면 .import에 그 자리가 적혀, 다른 프로젝트가 가져올 때마다 파일이 바뀐다. --check가 이것도 본다.

한 번으로 끝났다고 믿지 말고 --check가 0개라고 할 때까지 되풀이한다. 여러 모델이 같은 그림을 쓰면 Godot이 그 그림을 여러 갈래로 한꺼번에 다시 가져오다가 설정을 기본값으로 되돌리는 일이 있다. 메모리가 모자라면 valid=false로 남아 다시는 가져오지 않는다. 고칠 때 이 줄도 지워 다음에 다시 가져오게 한다.

그림은 VRAM 압축(색과 ORM은 BC7, 법선은 BC5)과 밉맵을 쓴다. 모델은 LOD를 직접 만들었으므로 Godot이 또 만들지 않게 한다.
"""
import argparse
import pathlib
import re
import sys

TEXTURE = {'compress/mode': '2', 'compress/high_quality': 'true', 'mipmaps/generate': 'true', 'detect_3d/compress_to': '0', 'compress/normal_map': '2'}
SCENE = {'meshes/generate_lods': 'false', 'meshes/create_shadow_meshes': 'true', 'animation/import': 'false', 'meshes/light_baking': '0'}


def rules(name):
    """원본 파일의 이름을 보고 지켜야 할 설정을 돌려준다."""
    if name.endswith('.glb'):
        return SCENE
    out = dict(TEXTURE)
    if '_normal.' in name:
        out |= {'compress/normal_map': '1', 'compress/high_quality': 'false'}
    if name.startswith('xmas_frost'):
        out |= {'process/fix_alpha_border': 'false', 'process/premult_alpha': 'false'}
    return out


def fixed(text, want):
    """설정을 맞춘 글과, 파일에 없는 이름의 목록."""
    missing = []
    text = text.replace('valid=false\n', '')
    for name, value in want.items():
        text, found = re.subn(rf'^{re.escape(name)}=.*$', f'{name}={value}', text, flags=re.M)
        if not found:
            missing.append(name)
    return text, missing


def main():
    ask = argparse.ArgumentParser(description='에셋 묶음의 Godot 가져오기 설정을 맞춘다')
    ask.add_argument('--check', action='store_true', help='고치지 않고 보기만 한다')
    ask.add_argument('folders', nargs='+', type=pathlib.Path, help='models와 textures가 든 에셋 묶음의 폴더')
    args = ask.parse_args()
    seen = changed = 0
    wrong = []
    for folder in args.folders:
        sources = sorted([*folder.glob('textures/*.png'), *folder.glob('models/*.glb')])
        if not sources:
            wrong.append(f'{folder}: 그림도 모델도 없다')
        for source in sources:
            seen += 1
            path = source.with_name(source.name + '.import')
            if not path.exists():
                wrong.append(f'{path}: 없다. 먼저 Godot으로 가져온다')
                continue
            old = path.read_text(encoding='utf8')
            text, missing = fixed(old, rules(source.name))
            home = f'source_file="res://assets/{folder.resolve().name}/{source.parent.name}/{source.name}"'
            if missing:
                wrong.append(f'{path}: 설정 이름이 없다: {", ".join(missing)}')
            if home not in old:
                wrong.append(f'{path}: res://assets 아래에서 가져온 것이 아니다')
            if text == old:
                continue
            changed += 1
            if args.check:
                wrong.append(f'{path}: ' + ('가져오지 못한 채로 남았다(valid=false)' if 'valid=false\n' in old else '설정이 다르다'))
            else:
                path.write_text(text, encoding='utf8', newline='\n')
    print(*wrong, sep='\n', end='\n' if wrong else '')
    print(f'{seen}개 중 {changed}개가 다르다' if args.check else f'{seen}개 중 {changed}개를 고쳤다')
    return 1 if wrong else 0


if __name__ == '__main__':
    sys.exit(main())
