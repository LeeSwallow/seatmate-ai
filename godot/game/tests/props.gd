extends SceneTree
func _init():
	for c in ["DirectionalLight3D","Environment","BaseMaterial3D","ReflectionProbe","CameraAttributesPractical","SpringBoneSimulator3D","Camera3D","Light3D"]:
		var l := []
		for p in ClassDB.class_get_property_list(c, true): if p.usage & PROPERTY_USAGE_EDITOR: l.append(p.name)
		print(c, ": ", ", ".join(l), "\n")
	for c in ["Input","DisplayServer"]:
		var l := []
		for m in ClassDB.class_get_method_list(c, true): if "ime" in m.name or "toast" in m.name or "window_get_native" in m.name: l.append(m.name)
		print(c, l)
	for c in ClassDB.get_class_list(): if "IK" in c or "Modifier3D" in c or "Area" in c and "Light" in c: printraw(c, " ")
	for p in ProjectSettings.get_property_list(): if "contact" in p.name or "ssr" in p.name or "screen_space" in p.name or "streaming" in p.name or "driver" in p.name: print(p.name, " = ", ProjectSettings.get_setting(p.name))
	quit()
