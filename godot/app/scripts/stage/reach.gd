## 화면에서 누른 곳이 무엇인지 알아낸다. (웹 scene.ts의 bodyAt, displayAt)

const Room := preload("stage.gd")

## 하린의 어디를 눌렀는지: cheek, headpat, poke, refuse(몸. 하린이 거절한다), talk. 아니면 ""
static func body_at(camera: Camera3D, skeleton: Skeleton3D, mouse: Vector2) -> String:
	var head: Variant = spot(camera, skeleton, "Head", 0.1)
	var neck: Variant = spot(camera, skeleton, "Head", -0.05)
	if head == null or neck == null:
		return ""
	var size: float = head.distance_to(neck) # 화면 속 15cm
	var near := func(bones: Array, far: float, up := 0.0) -> bool:
		return bones.any(func(bone: String) -> bool:
			var at: Variant = spot(camera, skeleton, bone, up)
			return at != null and at.distance_to(mouse) < size * far)
	if near.call(["LeftEye", "RightEye"], 0.32, -0.05):
		return "cheek"
	if head.distance_to(mouse) < size:
		return "headpat"
	if near.call(["LeftUpperArm", "RightUpperArm"], 0.7):
		return "poke"
	if near.call(["Chest"], 0.9) or near.call(["Spine"], 0.8):
		return "refuse"
	if head.distance_to(mouse) < size * 1.5 or near.call(["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"], 0.6):
		return "talk"
	return ""


## 뼈가 화면의 어디에 보이는지. 카메라 뒤에 있으면 null
static func spot(camera: Camera3D, skeleton: Skeleton3D, bone: String, up := 0.0) -> Variant:
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin + Vector3(0, up, 0)
	return null if camera.is_position_behind(at) else camera.unproject_position(at)


## 창을 눌렀는지
static func window_at(camera: Camera3D, mouse: Vector2) -> bool:
	var w := Room.WINDOW
	var hit: Variant = Plane(Vector3.BACK, w.z).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit != null and hit.x > w.left and hit.x < w.right and hit.y > w.bottom and hit.y < w.top
