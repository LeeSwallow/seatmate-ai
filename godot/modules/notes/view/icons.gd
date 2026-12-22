extends RefCounted
## 이 모듈의 아이콘. 24x24 칸에 직접 그렸다. $C는 선의 색, $T는 펜촉의 색으로 바뀐다.

const LINE := 'fill="none" stroke="$C" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"'

const SHAPES := {
	"ballpoint": '<path d="M5 19l1.2-4.2L16.6 4.4a1.9 1.9 0 0 1 2.7 0l.3.3a1.9 1.9 0 0 1 0 2.7L9.2 17.8z" $L/><path d="M14.4 6.6l3 3" $L/><path d="M4.2 19.8l1.5-4.6 3.1 3.1z" fill="$T"/>',
	"fountain": '<path d="M12 21c-.4-5.6-2.3-8.300-4.600-11.200L9.200 3h5.600l1.800 6.800C14.300 12.700 12.400 15.400 12 21z" $L/><path d="M12 20.500V12.600" stroke="$T" stroke-width="1.900" stroke-linecap="round"/><circle cx="12" cy="11" r="1.500" fill="$T"/>',
	"pencil": '<path d="M8.300 9L12 2.800 15.700 9v11.200H8.300z" $L/><path d="M8.300 9.200c1.200 1.200 2.500 1.200 3.700 0 1.200 1.200 2.500 1.200 3.700 0" $L/><path d="M10.600 5.200L12 2.800l1.400 2.400z" fill="$T" stroke="$T" stroke-width="1.200" stroke-linejoin="round"/><path d="M8.300 17.200h7.400" $L/>',
	"marker": '<path d="M8 13.500h8V19H8z" fill="$T" stroke="none"/><path d="M8 20.500v-7.200l2-2.300V6.200L14 3.800V11l2 2.300v7.200z" $L/><path d="M8 13.300h8" $L/>',
	"eraser": '<path d="M9.500 19.500L4.300 14.300a1.700 1.700 0 0 1 0-2.400l7.600-7.600a1.700 1.700 0 0 1 2.400 0l5.400 5.400a1.700 1.700 0 0 1 0 2.400l-7.400 7.400z" $L/><path d="M8.200 8l7.800 7.800M9.500 19.500H20" $L/>',
	"lasso": '<path d="M7.300 15.600C4.900 14.600 3.500 13 3.500 11c0-3.700 3.800-6.500 8.500-6.500s8.500 2.800 8.500 6.500-3.800 6.500-8.500 6.500c-1 0-1.900-.1-2.700-.300" $L stroke-dasharray="3.200 2.600"/><circle cx="7.600" cy="16.700" r="1.700" $L/><path d="M7.200 18.400c.2 1.300-.3 2.400-1.600 3.100" $L/>',
	"text": '<path d="M5.500 7V5h13v2M12 5v14M9.500 19h5" $L/>',
	"hand": '<path d="M12 3.500v17M3.500 12h17M9.500 6L12 3.500 14.500 6M9.500 18l2.500 2.500 2.500-2.500M6 9.500L3.500 12 6 14.500M18 9.500l2.500 2.500-2.500 2.500" $L/>',
	"undo": '<path d="M8.500 5L4.500 9l4 4" $L/><path d="M5 9h8.500a5.500 5.500 0 0 1 0 11H9" $L/>',
	"redo": '<path d="M15.500 5l4 4-4 4" $L/><path d="M19 9h-8.500a5.500 5.500 0 0 0 0 11H15" $L/>',
	"side": '<rect x="3.500" y="4.500" width="17" height="15" rx="2.500" $L/><path d="M9.500 4.500v15M6 8.500h1M6 11.500h1" $L/>',
	"add": '<path d="M12 5v14M5 12h14" $L/>',
	"search": '<circle cx="10.800" cy="10.800" r="6" $L/><path d="M15.300 15.300L20 20" $L/>',
	"link": '<path d="M10 14a4 4 0 0 0 5.700 0l3-3A4 4 0 0 0 13 5.300l-1.200 1.200M14 10a4 4 0 0 0-5.700 0l-3 3A4 4 0 0 0 11 18.700l1.200-1.200" $L/>',
	"export": '<path d="M12 4v10.500M8 10.500l4 4 4-4M5 16.500V19a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-2.500" $L/>',
	"template": '<rect x="5" y="3.500" width="14" height="17" rx="1.500" $L/><path d="M8 8.500h8M8 12h8M8 15.500h8" $L/>',
	"full": '<path d="M4.500 9V5.500a1 1 0 0 1 1-1H9M15 4.500h3.500a1 1 0 0 1 1 1V9M19.500 15v3.500a1 1 0 0 1-1 1H15M9 19.500H5.500a1 1 0 0 1-1-1V15" $L/>',
	"close": '<path d="M6 6l12 12M18 6L6 18" $L/>',
	"down": '<path d="M7 10l5 5 5-5" $L/>',
	"prev": '<path d="M14.500 6l-6 6 6 6" $L/>',
	"next": '<path d="M9.500 6l6 6-6 6" $L/>',
	"trash": '<path d="M4.500 7h15M9.500 7V4.800h5V7M6.500 7l.9 12.500h9.200L17.500 7M10 10.500v5.500M14 10.500v5.500" $L/>',
	"copy": '<rect x="8.500" y="8.500" width="11" height="11" rx="2" $L/><path d="M15.500 8.500v-2a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2" $L/>',
	"double": '<rect x="4" y="4" width="11" height="11" rx="2" $L/><path d="M18.500 9.500a1.500 1.500 0 0 1 1.500 1.500v7a2 2 0 0 1-2 2h-7a1.500 1.500 0 0 1-1.500-1.500M9.500 7v5M7 9.500h5" $L/>',
	"cut": '<circle cx="6.500" cy="6.800" r="2.500" $L/><circle cx="6.500" cy="17.200" r="2.500" $L/><path d="M8.700 8.200L19.500 17M8.700 15.800L19.500 7" $L/>',
	"task": '<rect x="4" y="4" width="16" height="16" rx="3.500" $L/><path d="M8 12.300l2.800 2.700L16 9.500" $L/>',
	"day": '<rect x="4" y="5.500" width="16" height="14.500" rx="2.500" $L/><path d="M4 10h16M8.500 3.500v4M15.500 3.500v4" $L/>',
	"book": '<path d="M6.500 3.500H18a1 1 0 0 1 1 1v15a1 1 0 0 1-1 1H6.500a2 2 0 0 1-2-2v-13a2 2 0 0 1 2-2zM8.500 3.500v17" $L/>',
	"import": '<path d="M12 4v10.500M8 8l4-4 4 4M5 16.500V19a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-2.500" $L/>',
	"shape": '<rect x="4" y="11" width="9" height="9" rx="1" $L/><circle cx="15.500" cy="8.500" r="4.700" $L/>',
}

static var _made := {}


## 만들어 둔 그림을 놓는다. 엔진이 먼저 꺼진 뒤에 놓이면 끝날 때 오류가 난다.
static func release() -> void:
	_made.clear()


## 두 배 크기로 그려 두고 줄여 쓴다. 화면 배율이 달라도 번지지 않는다.
static func icon(name: String, color: Color, tip := Color.TRANSPARENT) -> Texture2D:
	var key := "%s %s %s" % [name, color.to_html(), tip.to_html()]
	if not _made.has(key):
		var line := "#" + color.to_html(false)
		var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">' + SHAPES[name].replace("$L", LINE) + "</svg>"
		svg = svg.replace("$C", line).replace("$T", "#" + tip.to_html(false) if tip.a > 0.0 else line)
		var image := Image.new()
		image.load_svg_from_string(svg, 3.0)
		image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(Vector2i(24, 24))
		_made[key] = texture
	return _made[key]
