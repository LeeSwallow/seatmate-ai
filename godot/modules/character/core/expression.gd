@tool
extends Resource
## 표정 하나. expressions/*.tres 파일 하나가 표정 하나이고, 편집기의 인스펙터에서 바로 고칠 수 있다.

@export var id := ""
@export var label := ""
## emotion: 대사와 함께 오래 짓는 얼굴, blend: 두 마음이 섞인 얼굴, micro: 잠깐 스치는 얼굴
@export_enum("emotion", "blend", "micro") var kind := "emotion"
@export var tags: PackedStringArray = []
## 얼굴의 세부 모양과 세기. 이름은 VRoid의 Fcl_ 뒷부분이다(MTH_Fun, EYE_Joy_L ...).
## 끝에 _L, _R을 붙이면 한쪽만 움직인다. 모델에 한쪽 모양이 없으면 face_rig.gd가 나눠 만든다
@export var parts: Dictionary = {}
## 세부 모양이 없는 모델에서 대신 쓸 VRM 표준 표정과 세기
@export var instead: Dictionary = {}
@export_range(0, 1, 0.01) var blush := 0.0

@export_group("자세")
## 고개 기울기(+는 하린의 오른쪽), 고개 숙임, 몸을 앞으로 기울임, 시선 피하기(0.4보다 크면 피한다)
@export var tilt := 0.0
@export var nod := 0.0
@export var lean := 0.0
@export var away := 0.0

@export_group("움직임")
## 바뀌는 빠르기. 클수록 빠르다
@export var speed := 8.0
## 눈꺼풀을 이만큼 내린 채로 있는다
@export_range(0, 1, 0.01) var lids := 0.0
## 눈을 깜빡이는 횟수의 배수
@export var blink_rate := 1.0
## micro가 머무는 시간(초). 0이면 다음 표정이 올 때까지 남는다
@export var hold := 0.0
## 이 표정을 짓는 동안 가끔 스치는 작은 표정들
@export var micro: PackedStringArray = []
@export var micro_every := Vector2(5, 11)

@export_group("다른 모듈에서 쓰는 값")
## 이름표 옆의 기호. 그리는 것은 대화창이다
@export var mark := ""
## 함께 쓰면 어울리는 동작. 표정을 지을 때 미리 불러 둔다
@export var motions: PackedStringArray = []
