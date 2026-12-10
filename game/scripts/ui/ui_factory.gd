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

static func theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var result = Theme.new()
	if ResourceLoader.exists("res://assets/fonts/NotoSansSC.ttf"):
		var font = FontVariation.new()
		font.base_font = load("res://assets/fonts/NotoSansSC.ttf")
		var weight_tag = TextServerManager.get_primary_interface().name_to_tag("wght")
		font.variation_opentype = {weight_tag: 500.0}
		result.default_font = font
	else:
		var font = SystemFont.new()
		font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Arial"])
		result.default_font = font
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

static func label(parent: Node, text: String, point: Vector2, font_size: int = 20, color: Color = INK, width: float = 0) -> Label:
	var node = Label.new()
	# UI text needs smooth sampling at fractional window scales; world art keeps its own filter.
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Use the final font before text/size triggers minimum-size shaping.
	# Otherwise cold CJK text is shaped with a system fallback and AGAIN
	# when the control enters the themed tree (FIX-085).
	node.theme = theme()
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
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
	node.position = point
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
	return node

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
	node.add_theme_stylebox_override("panel", box(fill, Color("677052")))
	parent.add_child(node)
	return node

static func separator(parent: Node, point: Vector2, width: float) -> ColorRect:
	var node = ColorRect.new()
	node.color = Color("6d7453")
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
