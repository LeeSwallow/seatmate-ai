extends RefCounted
## 공용 명암의 입구. 다른 모듈과 본 앱은 이 파일의 상수만 부른다. 쓰는 법은 godot/docs/modules/look.md
##   const Look := preload("res://modules/look/look.gd")
##   var look := Look.Stage.new()

const Stage := preload("stage.gd") # 빛과 배경 한 벌. 미리보기와 시험 화면에 놓는다
const Rig := preload("core/rig.gd") # 인물의 빛만. 제 방이 있는 무대(본 앱)가 쓴다
const Coat := preload("core/coat.gd") # 인물 한 명의 재질
const Tone := preload("core/tone.gd") # 재질 하나의 톤
const Contact := preload("core/contact.gd") # 책상에 얹은 손이 닿는 그늘
