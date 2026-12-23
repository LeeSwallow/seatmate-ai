@tool
extends EditorScenePostImportPlugin
## 사람 모델(VRM)을 가져오면 명암에 쓸 것을 저절로 굽는다. 편집기 플러그인(addons/Godot-MToon-Shader/plugin.gd)이 켠다.
## 그래서 새 인물은 .vrm을 넣기만 하면 된다. 인물마다 가져오기 스크립트를 적지 않는다.

const Bake := preload("bake.gd")


func _post_process(scene: Node) -> void:
	if "vrm_meta" in scene:
		Bake.run(scene)
