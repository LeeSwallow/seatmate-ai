extends RefCounted
## 색, 글자 크기, 간격의 원본. 화면 코드에는 색이나 크기를 직접 적지 않고 여기 이름을 쓴다.

## 줄을 낱말 사이에서만 바꾸는 한국어 표기. "ko"만 적으면 "정리 / 를"처럼 낱말 가운데가 잘린다.
const KOREAN := "ko-u-lw-phrase"

## 100%일 때의 글자 크기. 13보다 작은 글자는 두지 않는다.
## 이름: [크기, 굵기, 줄 사이]
const TYPE := {
	&"Caption": [13, 500, 4],
	&"Small": [15, 450, 5],
	&"Body": [17, 450, 7],
	&"Strong": [17, 620, 3],
	&"Heading": [20, 680, 3],
	&"Title": [28, 720, 3],
	&"Number": [17, 560, 4],
	&"BigNumber": [44, 640, 0],
	&"Note": [29, 0, 0],
}
const TEXT_SCALES: Array[float] = [1.0, 1.1, 1.25, 1.5]

const TARGET := 44
const RADIUS := {sheet = 26, card = 18, control = 12, small = 8}
const SPACE := {xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32}

## 펜 색. 주제나 과목을 가를 때 쓴다. [옅은 바탕, 글자] 밝은 화면 / 어두운 화면
const INKS := {
	&"blue": [["#dfeafc", "#0b4fae"], ["#1d3357", "#a5caff"]],
	&"green": [["#dcf1e6", "#125f43"], ["#18392e", "#93ddbd"]],
	&"plum": [["#f1e3f6", "#74308c"], ["#3b2547", "#e2b6f2"]],
	&"coral": [["#fde4df", "#9c3220"], ["#4a261f", "#ffb8a8"]],
	&"ochre": [["#f8ebcc", "#744d00"], ["#3f3214", "#f0cd7c"]],
	&"slate": [["#e4e8ef", "#3c4659"], ["#2c3546", "#c3cddd"]],
}

const LIGHT := {
	bg = "#e9edf4", surface = "#ffffff", inset = "#f3f5f9", raised = "#ffffff",
	text = "#1b2130", muted = "#485165", line = "#d5dbe6", outline = "#76819a",
	accent = "#1667d9", accent_down = "#0f55b8", on_accent = "#ffffff", accent_soft = "#e0ebfc", accent_text = "#0a52b5",
	danger = "#b4263c", danger_soft = "#fbe4e7", good = "#13694c", good_soft = "#daf0e5", now = "#d1343f",
	focus = "#1667d9", harin = "#6f3d2b", harin_soft = "#f6dccb", track = "#dde2eb", thumb = "#ffffff", scrim = "#18203466", shadow = "#1b254018",
}
const DARK := {
	bg = "#0f131b", surface = "#1a202c", inset = "#222a38", raised = "#242d3c",
	text = "#eef2f9", muted = "#b4becf", line = "#313b4d", outline = "#8793a9",
	accent = "#7ab0ff", accent_down = "#9dc5ff", on_accent = "#0a1424", accent_soft = "#203454", accent_text = "#a5caff",
	danger = "#ff9ba6", danger_soft = "#482029", good = "#86d9b4", good_soft = "#173a2c", now = "#ff7d85",
	focus = "#a5caff", harin = "#f4cdb3", harin_soft = "#4a332a", track = "#232b39", thumb = "#465470", scrim = "#04070db8", shadow = "#00000059",
}
## 고대비에서 바꾸는 것만 적는다.
const LIGHT_CONTRAST := {
	bg = "#ffffff", inset = "#ffffff", text = "#000000", muted = "#262b36", line = "#3d4556", outline = "#1b2130",
	accent = "#0043a0", accent_down = "#00317a", accent_text = "#003c91", danger = "#8c0f24", good = "#0b4a34", now = "#a80f1d",
	focus = "#000000", track = "#ffffff", thumb = "#ffffff", harin = "#4f2717", shadow = "#00000000",
}
const DARK_CONTRAST := {
	bg = "#000000", surface = "#000000", inset = "#0b0e14", raised = "#0b0e14", text = "#ffffff", muted = "#dfe5ef", line = "#a9b3c5", outline = "#e6ebf4",
	accent = "#a9ccff", accent_down = "#d3e4ff", on_accent = "#000000", accent_text = "#c6ddff", danger = "#ffc2c9", good = "#aef0d1", now = "#ffa8ae",
	focus = "#ffe45c", track = "#0b0e14", thumb = "#1d2430", harin = "#ffdfcb", shadow = "#00000000",
}


static func palette(dark: bool, contrast: bool) -> Dictionary:
	var out: Dictionary = (DARK if dark else LIGHT).duplicate()
	if contrast:
		out.merge(DARK_CONTRAST if dark else LIGHT_CONTRAST, true)
	return out


## 두 색의 대비. 글자는 4.5, 고대비는 7을 넘겨야 한다.
static func contrast_of(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)
