extends RefCounted
## 마켓에만 있는 선 그림. theme/icons.json과 같은 눈금(24칸, 굵기 1.8)으로 직접 그렸다.

const PATHS := {
	"outfit": "<path d='M9 4.2 5.2 6 3 10.2l3 1.6.9-1.3V20h10.200v-9.500l.900 1.300 3-1.600L18.800 6 15 4.200c-.500 1.500-1.600 2.300-3 2.300s-2.500-.800-3-2.300z'/>",
	"character": "<circle cx='12' cy='8.200' r='4'/><path d='M4.800 20c.500-4 3.300-6.200 7.200-6.200s6.700 2.200 7.200 6.200'/>",
	"motion_pack": "<circle cx='14.200' cy='5' r='1.900'/><path d='M6 10.200l4-1.900 3.600 1.300 1.500 3.200 3.400.700M12.900 9.600l-2.100 5 3.200 2.300.600 4M10.300 15.500 8.600 18l-3.800.800'/>",
	"expression_pack": "<circle cx='12' cy='12' r='8.200'/><path d='M8.300 13.800c.800 1.700 2.100 2.500 3.700 2.500s2.900-.800 3.700-2.500M8.900 9.400v.6M15.100 9.400v.6'/>",
	"minigame": "<rect x='4.200' y='4.200' width='15.600' height='15.600' rx='3.600'/><path d='M8.700 8.700h.02M15.300 8.700h.02M12 12h.02M8.700 15.300h.02M15.300 15.300h.02' stroke-width='2.600'/>",
	"note_template": "<path d='M6 3.800h8.600L18.500 7.700v12.500H6z'/><path d='M14.300 3.800v4.200h4.200M9 12h6.500M9 15.600h6.500'/>",
	"theme": "<path d='M12 3.800a8.200 8.200 0 1 0 0 16.400c1.300 0 1.900-.900 1.500-2-.500-1.300.300-2.500 1.700-2.500h1.900a3.100 3.100 0 0 0 3.100-3.200C20.200 7.500 16.500 3.800 12 3.800z'/><path d='M8 11.500h.02M10.500 7.900h.02M14.700 8.200h.02' stroke-width='2.600'/>",
	"room_pack": "<rect x='4.500' y='4' width='15' height='16' rx='1.500'/><path d='M12 4v16M4.500 12h15'/>",
	"voice": "<path d='M4.500 10v4M8.250 7v10M12 4.500v15M15.750 7.500v9M19.500 10v4'/>",
	"shop": "<path d='M5.200 8.200h13.600l1 11.800H4.200zM8.600 10.700V7.400a3.400 3.400 0 0 1 6.800 0v3.300'/>",
	"search": "<circle cx='10.800' cy='10.800' r='6'/><path d='M15.300 15.300 20 20'/>",
	"heart": "<path d='M12 19.800S4.200 15.300 4.200 9.700A4.100 4.100 0 0 1 12 8a4.100 4.100 0 0 1 7.800 1.700c0 5.600-7.800 10.100-7.800 10.100z'/>",
	"heart_on": "<path d='M12 19.800S4.200 15.300 4.200 9.700A4.100 4.100 0 0 1 12 8a4.100 4.100 0 0 1 7.800 1.700c0 5.600-7.800 10.100-7.800 10.100z' fill='#fff'/>",
	"box": "<path d='M4.500 8.200 12 4.200l7.500 4v7.700l-7.500 4-7.500-4zM4.500 8.200l7.500 4 7.500-4M12 12.200v7.700'/>",
	"warn": "<path d='M12 4.500 20.500 19.500h-17zM12 10v4.500M12 17h.02'/>",
	"folder": "<path d='M3.800 18.500V6.500h5.700l2 2.300h8.700v9.700z'/>",
	"link": "<path d='M13.500 5h5.500v5.500M19 5l-8 8M16.500 13.500V19H5V7.500h5.500'/>",
}

static var _made: Dictionary = {}


static func get_icon(name: String, size := 22) -> Texture2D:
	var key := "%s %d" % [name, size]
	if not _made.has(key):
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#fff' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % PATHS.get(name, PATHS.box)
		_made[key] = DPITexture.create_from_string(svg, size / 24.0)
	return _made[key]


## 버튼에 그림을 넣는다. 글자 크기를 따라 커진다
static func dress(b: Button, name: String, size := 20) -> void:
	var fit := func() -> void:
		var want := get_icon(b.get_meta(&"market_icon"), roundi(size * maxf(1.0, b.get_theme_constant("scale", "Seat") / 100.0)))
		if b.icon != want:
			b.icon = want
	b.set_meta(&"market_icon", name)
	b.icon = get_icon(name, size)
	b.theme_changed.connect(fit)
	b.tree_entered.connect(fit)


static func change(b: Button, name: String) -> void:
	b.set_meta(&"market_icon", name)
	b.theme_changed.emit()


static func release() -> void:
	_made.clear()
