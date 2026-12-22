extends Control
var service: RefCounted
func start(s: RefCounted, _scope: String) -> void:
	service = s
