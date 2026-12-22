extends RefCounted
## 소품을 놓을 자리. 이름으로 찾는다.
##  1. 방 장면 안의 Marker3D 가운데 "season_anchor" 그룹에 든 것 (이름이나 메타 anchor가 같으면 그 자리)
##  2. modules/seasons/anchors/<장소>.json
## 둘 다 없으면 그 소품만 놓지 않는다.

const GROUP := &"season_anchor"

var spots: Dictionary = {}
var place := ""


func open(where: String, room: Node = null) -> void:
	place = where
	spots = {}
	var file: String = (get_script() as Script).resource_path.get_base_dir().path_join("../anchors/%s.json" % where).simplify_path()
	if FileAccess.file_exists(file):
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if got is Dictionary and got.get("anchors") is Dictionary:
			spots = got.anchors
	if room and room.is_inside_tree():
		for n in room.get_tree().get_nodes_in_group(GROUP):
			if n is Node3D and (room == n or room.is_ancestor_of(n)):
				var key := str(n.get_meta("anchor", n.name))
				var was: Dictionary = spots.get(key, {})
				spots[key] = was.merged({node = n}, true)


func has(name: String) -> bool:
	return spots.has(name)


## 방 좌표의 자리와 방향
func at(name: String) -> Transform3D:
	var s: Dictionary = spots.get(name, {})
	if s.get("node") is Node3D and is_instance_valid(s.node):
		return (s.node as Node3D).global_transform
	var p: Array = s.get("at", [0, 0, 0])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(s.get("turn", 0.0))), Vector3(p[0], p[1], p[2]))


## 자리에 딸린 값(창의 크기 같은 것)
func about(name: String) -> Dictionary:
	return spots.get(name, {})
