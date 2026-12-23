@tool
extends EditorPlugin
const inspector_plugin_class = preload("./inspector_mtoon.gd")
# SeatMate: 사람 모델을 가져올 때 명암에 쓸 것을 굽는다. 원본에 없는 부분이다
const SeatMateBake = preload("res://modules/look/core/bake_plugin.gd")
var seatmate_bake := SeatMateBake.new()

var inspector_plugin: Object = null


func _enter_tree() -> void:
	inspector_plugin = inspector_plugin_class.new()
	add_inspector_plugin(inspector_plugin)
	add_scene_post_import_plugin(seatmate_bake)


func _exit_tree() -> void:
	remove_inspector_plugin(inspector_plugin)
	remove_scene_post_import_plugin(seatmate_bake)
	inspector_plugin = null
