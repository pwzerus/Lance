class_name UIFactory
extends RefCounted

const INK = Color("e9dfc5")
const MUTED = Color("a8ad9b")
const GOLD = Color("c5a568")
const DARK = Color("15221e")
const ButtonPlate = preload("res://scripts/ui/tournament_button.gd")
const BRASS_INK = Color("211d14")
static var _shared_theme: Theme
static var _compact_styles: Dictionary = {}

const Lingo = preload("res://scripts/core/lingo162.gd")
const Surface = preload("res://scripts/ui/style162.gd")
const PAPER = Color("d6c49b")
const OCHRE = Color("8a6a2c")
## Ink for labels written on parchment, keyed by the colour used on leather.
const PAPER_INK = {"e9dfc5":"2b2013","a8ad9b":"5f4d33","c5a568":"7a2418","efb566":"96300f","9bd28a":"2f5c2a"}
static var _faces: Dictionary = {}
static var _fits: Dictionary = {}

## UI-162: titles, inscriptions and running text use three separate faces.
static func face(role: String) -> Font:
	var key = role+("_en" if Lingo.english else "_zh")
	if _faces.has(key): return _faces[key]
	var tags = TextServerManager.get_primary_interface()
	var body = FontVariation.new()
	body.base_font = load("res://assets/fonts/NotoSansSC.ttf")
	body.variation_opentype = {tags.name_to_tag("wght"): 500.0}
	if key=="body_zh":
		_faces[key] = body
		return body
	var path = {"title_zh":"ZhiMangXing","head_zh":"ZCOOLXiaoWei","title_en":"PirataOne","head_en":"Almendra-Bold","body_en":"Alegreya","figure_en":"Alegreya"}[key]
	var font = FontVariation.new()
	font.base_font = load("res://assets/fonts/%s.ttf" % path)
	if key in ["body_en","figure_en"]:
		font.variation_opentype = {tags.name_to_tag("wght"): 560.0 if key=="body_en" else 800.0}
		# Old-style figures read poorly in stat tables.
		font.opentype_features = {tags.name_to_tag("lnum"): 1}
	font.fallbacks = [body]
	_faces[key] = font
	return font

## Swap language: fonts, styles and cached measurements follow it.
static func set_language(language: String) -> bool:
	if Lingo.english==(language=="en") and TranslationServer.get_locale().begins_with("en")==Lingo.english: return false
	Lingo.apply(language)
	_shared_theme = null
	_compact_styles.clear()
	_fits.clear()
	return true

static func theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var result = Theme.new()
	result.default_font = face("body")
	for kind in ["Button","AcceptDialog"]: result.set_font("font",kind,face("head"))
	result.set_font("title_font","Window",face("head"))
	result.default_font_size = 18
	result.set_color("font_color", "Label", INK)
	result.set_color("font_color", "Button", INK)
	result.set_color("font_hover_color", "Button", Color("fff0c7"))
	result.set_color("font_disabled_color", "Button", Color("a8ad9b"))
	result.set_font_size("font_size", "Button", 19)
	result.set_constant("outline_size", "Label", 0)
	var green={"normal":"green","hover":"green_hover","pressed":"green_down","hover_pressed":"green_down","disabled":"disabled","focus":"focus"}
	for state in green:
		var finish=green[state]
		result.set_stylebox(state, "Button", ButtonPlate.new(finish))
	for state in green:
		var listed = ButtonPlate.new(green[state])
		listed.content_margin_left = 24
		listed.content_margin_right = 24
		for kind in ["OptionButton","CheckButton"]: result.set_stylebox(state,kind,listed)
	result.set_constant("arrow_margin","OptionButton",20)
	result.set_type_variation("BrassAction", "Button")
	var brass={"normal":"brass","hover":"brass_hover","pressed":"brass_down","hover_pressed":"brass_down"}
	for state in brass:
		var finish=brass[state]
		result.set_stylebox(state, "BrassAction", ButtonPlate.new(finish))
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
		result.set_color(state,"BrassAction",BRASS_INK)
	result.set_stylebox("panel", "PopupMenu", box(Color("1b2923"), GOLD, 5))
	result.set_color("font_color", "PopupMenu", INK)
	result.set_font_size("font_size", "PopupMenu", 18)
	result.set_stylebox("panel", "AcceptDialog", box(Color("15221e"), GOLD, 5))
	_shared_theme = result
	return result

static func box(fill: Color = Color("15221e"), border: Color = Color("57604a"), radius: int = 4) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

static func _on_paper(node: Node) -> bool:
	# The closest surface decides. A leather card laid on parchment stays dark.
	while node!=null:
		if node.has_meta("surface162"): return node.get_meta("surface162")=="paper"
		if node is Button: return false
		node = node.get_parent()
	return false

static func ink(parent: Node, color: Color) -> Color:
	if not _on_paper(parent): return color
	var key = color.to_html(false)
	if PAPER_INK.has(key): return Color(PAPER_INK[key])
	return color.darkened(.62) if color.get_luminance()>.4 else color

static func _role(text: String, font_size: int, color: Color) -> String:
	if text.is_empty() or text.contains("\n"): return "body"
	if font_size>=30: return "title"
	# Short inscriptions only. Sentences keep the plain reading face.
	if text.length()<=24 and (font_size>=20 or (font_size>=16 and color==GOLD)): return "head"
	return "body"

## Almendra draws 0 and 1 like letters, so English figures use bold Alegreya.
static func _numeric(text: String) -> bool:
	if not Lingo.english: return false
	for i in range(text.length()):
		if text.unicode_at(i)>=48 and text.unicode_at(i)<=57: return true
	return false

static func _fit_lines(text: String, role: String, font_size: int, width: float) -> int:
	# English runs longer. Keep each paragraph inside the height it had.
	var key = "%s|%s|%d|%d" % [text,role,font_size,int(width)]
	if _fits.has(key): return _fits[key]
	var said = Lingo.say(text)
	var plain: Font = _faces.get("body_zh")
	if plain==null: plain = load("res://assets/fonts/NotoSansSC.ttf")
	var room = plain.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,width,font_size).y
	# Wide paragraphs on cards have a spare line below them.
	var rows = roundi(room/plain.get_height(font_size))
	if width>=380 and font_size>=17 and rows in [2,3]: room += plain.get_height(font_size)*.9
	var font = face(role)
	var result = roundi(font_size*1.1)
	var least = maxi(11,roundi(font_size*.68))
	while result>least and font.get_multiline_string_size(said,HORIZONTAL_ALIGNMENT_LEFT,width,result).y>room+2: result -= 1
	if _fits.size()>1500: _fits.clear()
	_fits[key] = result
	return result

static func label(parent: Node, text: String, point: Vector2, font_size: int = 20, color: Color = INK, width: float = 0) -> Label:
	var node = Label.new()
	# UI text needs smooth sampling at fractional window scales; world art keeps its own filter.
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Use the final font before text/size triggers minimum-size shaping.
	# Otherwise cold CJK text is shaped with a system fallback and AGAIN
	# when the control enters the themed tree (FIX-085).
	node.theme = theme()
	var role = _role(text,font_size,color)
	if role=="head" and _numeric(text): role = "figure"
	var font = face(role)
	var shown = font_size
	if Lingo.english: shown = _fit_lines(text,role,font_size,width) if width>0 and not text.is_empty() else roundi(font_size*1.05)
	elif role=="title": shown = roundi(font_size*1.12)
	if role!="body": node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size", shown)
	node.add_theme_color_override("font_color", ink(parent,color))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0:
		# Wrapping must precede size assignment: the unwrapped text's minimum
		# width otherwise clamps size and remains after wrapping is enabled.
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		node.custom_minimum_size.x = width
		node.size.x = width
	# Setting position/size can query the minimum size. Finish font and wrap
	# configuration before assigning the text, avoiding cold CJK shaping at
	# the default 18px followed by the real result-heading size (42px).
	# Faces differ in ascent. Share one baseline with the original layout.
	node.position = point+Vector2(0,0.0 if not Lingo.english and text.contains("·") else maxf(0,1.16*font_size-font.get_ascent(shown))) if role!="body" or Lingo.english else point
	node.text = text
	parent.add_child(node)
	if width > 0:
		# Theme inheritance reshapes CJK text on enter_tree. Apply the fixed
		# paragraph width after that minimum-size notification has completed.
		node.set_deferred("size", Vector2(width, 0))
	return node

static func button(parent: Node, text: String, rect: Rect2, callback: Callable, primary: bool = false) -> Button:
	var node = Button.new()
	# UI text needs smooth sampling at fractional window scales; world art keeps its own filter.
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.theme = theme()
	if Lingo.english: node.clip_text = true
	node.text = text
	node.position = rect.position
	node.size = rect.size
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:node.theme_type_variation = &"BrassAction"
	node.pressed.connect(callback)
	parent.add_child(node)
	if rect.size.y < 48:
		node.add_theme_font_size_override("font_size",mini(19,int(rect.size.y*.48)))
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			node.add_theme_stylebox_override(state,compact_style(node.get_theme_stylebox(state)))
		node.set_deferred("size",rect.size)
	if Lingo.english:
		# Long captions shrink inside the same target instead of widening it.
		fit_caption.call_deferred(node.get_instance_id())
	return node

## Runs a frame later. The page, and this button, may be gone by then.
static func fit_caption(id: int) -> void:
	var node = instance_from_id(id) as Button
	if node==null or not Lingo.english: return
	if _numeric(node.text): node.add_theme_font_override("font",face("figure"))
	var style = node.get_theme_stylebox("normal")
	var room = node.size.x-style.get_margin(SIDE_LEFT)-style.get_margin(SIDE_RIGHT)
	var font = node.get_theme_font("font")
	var font_size = node.get_theme_font_size("font_size")
	var said = Lingo.say(node.text)
	while font_size>11 and font.get_string_size(said,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>room: font_size -= 1
	node.add_theme_font_size_override("font_size",font_size)

## Camp entries hang as coloured banners or boards instead of equal plates.
static func dress(node: Button, shape: String, cloth: Color, emblem: String, font_size: int, side: float = 44) -> void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style = Surface.make(shape,cloth.darkened(.35) if state=="disabled" else cloth,Color("e3c585") if shape=="banner" else Color("2a1d12"))
		style.lift = .10 if state=="hover" else (-.10 if state.ends_with("pressed") else 0.0)
		style.content_margin_left = side+28
		style.content_margin_right = 26 if shape=="banner" else 12
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		node.add_theme_stylebox_override(state,style)
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
		node.add_theme_color_override(state,Color("fff3d3"))
	node.add_theme_color_override("font_outline_color",Color(0,0,0,.55))
	node.add_theme_constant_override("outline_size",4)
	node.add_theme_font_size_override("font_size",font_size)
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var device = Surface.Emblem.new()
	device.kind = emblem
	device.position = Vector2(19,(node.size.y-side)*.5)
	device.size = Vector2(side,side)
	node.add_child(device)

static func compact_style(source: StyleBox)->StyleBox:
	if not _compact_styles.has(source):
		var style:StyleBox=source.duplicate()
		style.content_margin_top=4
		style.content_margin_bottom=4
		_compact_styles[source]=style
	return _compact_styles[source]

static func mark_selection(button: Button)->void:
	# The selected guard or tab keeps its brass face while hovered.
	var compact := button.get_theme_stylebox("normal").content_margin_top<6
	for state in ["pressed","hover_pressed"]:
		var source := theme().get_stylebox("hover" if state=="hover_pressed" else "normal","BrassAction")
		button.add_theme_stylebox_override(state,compact_style(source) if compact else source)
		button.add_theme_color_override("font_"+state+"_color",BRASS_INK)

static func panel(parent: Node, rect: Rect2, fill: Color = Color(.07,.12,.095,.95)) -> Panel:
	var node = Panel.new()
	node.position = rect.position
	node.size = rect.size
	node.add_theme_stylebox_override("panel", Surface.make("leather",fill,Color("7d7448")))
	node.set_meta("surface162","leather")
	parent.add_child(node)
	return node

## Reading matter sits on parchment. Labels added to it switch to dark ink.
static func sheet(parent: Node, rect: Rect2) -> Panel:
	var node = panel(parent,rect)
	node.add_theme_stylebox_override("panel", Surface.make("parchment",PAPER,OCHRE))
	node.set_meta("surface162","paper")
	return node

static func ornament(parent: Node, point: Vector2, width: float, centred: bool = true) -> Control:
	var node = Surface.Ornament.new()
	node.position = point
	node.size = Vector2(width,1)
	node.centred = centred
	parent.add_child(node)
	return node

static func separator(parent: Node, point: Vector2, width: float) -> ColorRect:
	var node = ColorRect.new()
	node.color = Color("8f7446") if _on_paper(parent) else Color("6d7453")
	node.position = point
	node.size = Vector2(width, 1)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

static func focus_actions(controls: Array, initial: int = 0) -> void:
	# Explicit modal navigation prevents keyboard focus from escaping to the
	# dimmed menu or live battle HUD. Paths are relative to each control.
	if controls.is_empty(): return
	for index in range(controls.size()):
		var control: Control = controls[index]
		var next = control.get_path_to(controls[(index+1)%controls.size()])
		var previous = control.get_path_to(controls[(index+controls.size()-1)%controls.size()])
		control.focus_next = next
		control.focus_previous = previous
		control.focus_neighbor_left = previous
		control.focus_neighbor_right = next
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
	controls[clampi(initial,0,controls.size()-1)].grab_focus()

static func check(parent: Node, text: String, value: bool, point: Vector2, callback: Callable) -> CheckButton:
	var node = CheckButton.new()
	# UI text needs smooth sampling at fractional window scales; world art keeps its own filter.
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.text = text
	node.position = point
	node.size = Vector2(340,42)
	node.button_pressed = value
	node.toggled.connect(callback)
	parent.add_child(node)
	# The inherited button padding otherwise makes a 42px switch 54px high,
	# covering the explanatory caption and adjacent pause controls.
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var style = node.get_theme_stylebox(state).duplicate()
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		node.add_theme_stylebox_override(state,style)
	node.set_deferred("size",Vector2(340,42))
	return node
