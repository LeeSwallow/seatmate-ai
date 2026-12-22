# kit: 물건을 코드로 만드는 공용 도구

촘촘한 모델과 가벼운 모델을 한 번에 만들고, 촘촘한 쪽의 모양과 색을 가벼운 쪽의 그림으로 굽고, GLB로 내보낸다. Blender 5.2에서 확인했다.

```python
import sys
sys.path[:0] = [r'D:/Workspace/Projects/SeatMate-Godot/tools/blender']
import kit
from kit import Look, Prop

kit.start(threads=4)                       # 빈 장면, CPU만 쓴다
WOOD = Look('#e4d7c3', rough=0.46, kind='wood', color2='#cbb799')

cup = Prop('cup', extrude=0.004, ground=True)     # ground: 바닥에 놓여 생기는 그늘도 굽는다
cup.lathe([(0.03, 0), (0.038, 0.09), (0.036, 0.09), (0.028, 0.004), (0, 0.004)], Look('#f6ecd9'))
cup.box(0.02, 0.01, 0.002, Look('#dd7a63'), (0, 0.05, 0.036), low=False)   # low=False: 게임 모델에는 넣지 않고 그림으로만 남긴다

props = [cup]
kit.pack_uv(props, 1024)
kit.bake_set('my_set', props, 'D:/.../assets/내묶음/textures', size=1024)
for p in props:
    kit.export_glb(f'D:/.../assets/내묶음/models/{p.name}.glb', p.spread(), material='my_set', textures='../textures/my_set')
```

실행: `blender.exe --background --factory-startup --python 내파일.py`

- 좌표는 Godot과 같다. 미터, y가 위, 앞이 +z. 자리는 `(x, y, z, rx, ry, rz)`로 적고 각도는 라디안이다.
- 모양: `box` `cyl` `lathe` `tube` `sheet`(휜 판) `prism`(다각형 판) `quad`(그림을 붙이는 면) `add(함수, ...)`(직접 만든 bmesh), `shapes.solid(물체)`(Blender 물체를 그대로).
- 자리를 여러 개 주면 같은 모양을 되풀이해 놓고 그림은 하나만 쓴다.
- `dens`는 그림에서 차지할 크기, `cut='-y'`는 보이지 않아 버릴 면, `minor=True`는 멀리서 사라질 조각이다.
- 칠: `Look(color, rough, metal, kind, ...)`. kind는 plain, wood, fabric, perf(타공), speck, brick, image. `emit`을 주고 `bake_set(emission=True)`로 구우면 발광 그림이 따로 나온다.
- `bake_set`은 색과 노말을 구울 때 조각을 서로 떼어 놓으므로, 조각끼리 겹쳐도 옆 조각의 색이 묻지 않는다. 그늘만 붙여 놓고 굽는다.
- 결과: `_albedo`(sRGB), `_normal`(OpenGL, +Y), `_orm`(R=AO, G=거칠기, B=금속), 필요하면 `_emission`. GLB는 그림을 품지 않고 바깥 파일을 가리킨다.
- 한 장 찍어 보기: `blender.exe --background --factory-startup --python kit/preview.py -- 나올그림.png 모델.glb [--back] [--lod1] [--turn 28] [--pitch 18]`

`pack_uv`, `bake_set`은 물건을 여러 개 넣어 그림 한 벌을 나눠 쓰게 하는 것이 기본이다. 그림이 늘어날수록 VRAM과 그리기 횟수가 늘어난다.

## Godot으로 가져오는 설정

뽑은 GLB와 그림은 `.import`와 함께 저장소에 넣는다. 빠지면 받는 사람마다 Godot의 기본값(압축 없음, 밉맵 없음)으로 들어간다. 강의실 한 묶음만 빠져도 그림이 VRAM을 120MB 더 쓰고, 천장 타일과 문에 붙인 글이 멀리서 자글거렸다.

```sh
godot --headless --path <묶음을 res://assets/<묶음>으로 연결한 프로젝트> --import
python kit/import_rules.py ../../assets/<묶음>            # 설정을 고친다
godot --headless --path <같은 프로젝트> --import
python kit/import_rules.py --check ../../assets/<묶음>    # 0개가 다르다고 할 때까지 되풀이한다
```

- 새로 더하거나 다시 뽑은 뒤에는 `--check`를 돌린다. `.import`가 없거나, 설정이 다르거나, 가져오지 못한 채 남은 것이 있으면 1로 끝난다.
- 셰이더 옆에 생기는 `.uid`도 함께 넣는다.
