extends RefCounted
## API 키처럼 남에게 보이면 안 되는 값을 설정과 따로 둔다. 설정 파일을 복사하거나 보고서를 보내도 키가 섞이지 않는다.
## 이 기기에서만 풀리게 암호를 건다. 파일만 새어 나갔을 때를 막는 것이고, 이 컴퓨터를 쓰는 사람을 막지는 못한다.

const PATH := "user://secrets.cfg"
const SECTION := "keys"


static func recall(name: String, path := PATH) -> String:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load_encrypted_pass(path, _lock()) != OK:
		return ""
	return str(file.get_value(SECTION, name, ""))


## 빈 글을 주면 지운다. 저장하지 못하면 false
static func keep(name: String, value: String, path := PATH) -> bool:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path):
		file.load_encrypted_pass(path, _lock()) # 다른 기기에서 복사해 온 파일이면 풀리지 않는다. 새로 쓴다
	if value == "":
		if file.has_section_key(SECTION, name):
			file.erase_section_key(SECTION, name)
	else:
		file.set_value(SECTION, name, value)
	return file.save_encrypted_pass(path, _lock()) == OK


static func _lock() -> String:
	return ("seatmate/" + OS.get_unique_id()).sha256_text()
