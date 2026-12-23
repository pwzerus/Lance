extends Node
## Always runs, including when the battle has paused the SceneTree.
## A frame cap alone only slows the minimized-window allocation leak. Stop
## rebuilding canvas geometry while the OS cannot present the main window.
var was_suspended = false

# MEM-141: only unreferenced previews are disposable. Live rider, shield and
# mount nodes own their displayed resources independently of these caches.
const Gear141=preload("res://scripts/visual/equipment_art.gd")
const Mount141=preload("res://scripts/visual/horse_skin.gd")
var next_probe141=0
var pressure141=false
var trims141=0

func _check_pressure141(free_bytes:int)->void:
	if free_bytes<=0:return
	# Hysteresis prevents cycling the same textures on each menu change.
	if pressure141:
		if free_bytes>=1152*1048576:
			pressure141=false
			Gear141.compact141=false
			Mount141.compact141=false
	elif free_bytes<832*1048576:
		pressure141=true
		trims141+=1
		Gear141.compact141=true
		Mount141.compact141=true
		Gear141.trim141()
		Mount141.trim141()

func _poll141()->void:
	if OS.get_name()!="Windows":return
	var now=Time.get_ticks_msec()
	if now<next_probe141:return
	next_probe141=now+500
	# Godot 4.5 Windows exposes physical available pages as "free".
	# "available" reports a commit limit, not available physical memory.
	_check_pressure141(int(OS.get_memory_info().get("free",-1)))

# VIEW-159: show every 120 Hz riding step on a fast display. A 60 Hz display
# is unchanged, and drawing beyond the simulation rate would add no motion.
const BASE_FPS159 = 60
const HIGH_FPS159 = 120
static func target_fps159(high: bool, refresh: float) -> int:
	if not high or not is_finite(refresh) or refresh<=BASE_FPS159: return BASE_FPS159
	return mini(HIGH_FPS159,roundi(refresh))

var frame_cap159 = BASE_FPS159
var next_display159 = 0

func _poll_display159() -> void:
	var now = Time.get_ticks_msec()
	if now<next_display159: return
	next_display159 = now+500 # Also follows a window moved to another screen.
	var refresh = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	var state = get_node_or_null("/root/GameState")
	frame_cap159 = target_fps159(state==null or bool(state.profile.settings.get("high_fps",true)),refresh)

static func suspended() -> bool:
	return DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100

func _unhandled_input(event: InputEvent) -> void:
	# Window controls remain available while the game and its Main node pause.
	# Keep one owner so an unpaused press cannot toggle twice.
	if get_parent().shutting_down:
		return
	if event is InputEventKey and event.pressed and not event.echo and KEY_F11 in [event.keycode,event.physical_keycode]:
		var fullscreen = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	_poll141()
	var hidden = suspended()
	_poll_display159()
	Engine.max_fps = 10 if hidden else frame_cap159
	var main = get_parent()
	if was_suspended and not hidden:
		# Pending redraws may have been cleared during minimize. Paused riders do
		# not run _process, so explicitly restore every canvas once, even paused.
		_redraw_tree(main)
	was_suspended = hidden
	if hidden and is_instance_valid(main.battle) and not main.battle.paused and not main.battle.is_finished:
		# Preserve the game's existing explicit Resume flow and clear held input.
		# Never automatically unpause a player who was already paused.
		main.battle._toggle_pause()

func _redraw_tree(node: Node) -> void:
	if node is CanvasItem:
		node.queue_redraw()
	for child in node.get_children():
		_redraw_tree(child)
