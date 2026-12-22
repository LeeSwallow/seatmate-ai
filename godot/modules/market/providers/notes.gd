extends "builtin.gd"
## 노트 모듈의 속지를 마켓 항목으로 보여 준다. notes/data/templates.json에 속지를 더하면 여기에도 저절로 나온다.

const TEMPLATES := "res://modules/notes/core/templates.gd"
# 이름만으로는 무엇인지 알기 어려운 것의 설명. 여기에 없는 속지는 이름 그대로 나온다
const ABOUT := {
	"ruled": ["줄 노트", "8mm 간격의 줄과 왼쪽 여백 선", ["필기"], ["campus"]],
	"grid": ["모눈 노트", "5mm 모눈. 표와 그림을 맞춰 그리기 좋다", ["필기", "그림"], ["office"]],
	"dot": ["점 노트", "5mm 간격의 점. 줄과 그림을 섞어 쓰기 좋다", ["필기", "그림"], ["focus"]],
	"cornell": ["코넬 노트", "핵심 낱말, 필기, 요약 칸이 나뉜 종이", ["필기", "복습"], ["campus", "focus"]],
	"meeting": ["회의록", "참석자, 안건, 정한 것과 할 일 칸", ["회의"], ["office"]],
	"seminar": ["세미나 노트", "발표자와 질문, 더 볼 것을 적는 칸", ["발표"], ["campus"]],
	"blank": ["무지 노트", "아무것도 그어지지 않은 종이", ["그림"], []],
}


func discover(catalog: RefCounted) -> void:
	if not ResourceLoader.exists(TEMPLATES):
		return
	for t: Dictionary in load(TEMPLATES).all():
		var about: Array = ABOUT.get(t.id, [t.name, t.get("about", "노트에 쓰는 종이"), [], []])
		catalog.add({
			"schema": "seatmate.item/1", "id": "note_template." + str(t.id).replace("_", "-"), "kind": "note_template", "version": "1.0.0",
			"name": about[0], "summary": about[1], "price": 0, "tags": about[2], "collections": about[3],
			"credits": [{"name": "SeatMate", "role": "만듦"}],
			"license": {"name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true},
			"payload": {"template": t.id},
		}, TEMPLATES.get_base_dir().path_join("../data").simplify_path())
