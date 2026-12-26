class_name BattleScene
extends Node2D
const Trace099 = preload("res://scripts/core/frame_trace099.gd")

signal finished(result: Dictionary)
signal exit_requested
signal replay_requested
signal lesson_completed
signal lesson_exit_requested

const Model = preload("res://scripts/core/joust_match.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
const FX = preload("res://scripts/visual/impact_fx.gd")
const Cues = preload("res://scripts/visual/combat_cues.gd")
const Exchange = preload("res://scripts/visual/exchange_director.gd")
const UI = preload("res://scripts/ui/ui_factory.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Guide = preload("res://scripts/core/practice_guide.gd")
const FreeDuel120 = preload("res://scripts/core/free_duel120.gd")
const BACKGROUND = preload("res://assets/art/pixel_v03/tournament_field.png")
const WAR_BACKGROUND = "res://assets/art/pixel_v03/campaign_field.png"

# Main stages first rendering across frames; standalone rule fixtures retain
# synchronous construction. Gameplay never advances before the full view exists.
var staged_startup = false
var presentation_ready = false
var preparation_pause_requested = false
# WAGER-161: set by main for a staked rival bout.
var staked161 = false

func stake_live161() -> bool:
	return not is_finished and match_model!=null and (match_model.phase!="ready" or match_model.pass_number>1)
var preparation_stage = 0
var preparation_frame = 0
var preparation_layer: CanvasLayer
var match_model: JoustMatch
var mode = "arena"
var world: Node2D
var riders: Array = []
var rail: Node2D
var track: Node2D
var backdrop: TextureRect
var effects: ImpactFX
var hud: Control
var fall_badge137:Control
var hud_brand113: Label
var hud_context113: Label
var hud_status_strip113: Control
var hud_guard_help113: Label
var hud_speed_caption113: Label
const Status098 = preload("res://scripts/ui/combat_status098.gd")
var status_gauges: Control
var debug_numbers: Label
var callout: Label
var subcallout: Label
var pass_label: Label
var hint: Label
var intermission: Label
var pause_panel: Control
var pause_save_notice: Label
const Journey164 = preload("res://scripts/core/expedition131.gd")
const Rules167 = preload("res://scripts/core/rules167.gd")
var knack_told164 = ""
var knack_until164 = 0
var paused = false
var pause_started = 0
var is_finished = false
var terminal_at = 0
var fall_frame_size = Vector2.ZERO
var camera_subject_bounds = Rect2()
var departure_elapsed = 0.0
var last_visual_time = 0
var exchange_director = Exchange.new()
var exchange_state: Dictionary = exchange_director.sample()
var contact_first_frame_pending = false
var contact_audio: Array[Dictionary] = []
var shake = 0.0
var impact_kick = Vector2.ZERO
var camera_impact_age = 1.0
var camera_impact_strength = -1.0
var camera_impact_attacker = 2147483647
# FEEL-097: momentum direction, ring length and pitch of the current jolt.
var impact_drift = 0.0
var impact_life = .48
var impact_frequency = 6.5
var impact_grade: Control
var noise = FastNoiseLite.new()
var wheel_lean = 0.0
var touch132 = preload("res://scripts/core/duel_touch132.gd").new()
var using_touch132 := false
var touch_lean: float:
	get: return touch132.lean
var touch_aim: Vector2:
	get: return touch132.aim
var aim_pointer = Vector2(1150,400)
var pointer_aim = -.08
var pointer_height120=0.0
var pointer_height_valid120=false
var last_mouse_aim127 := Vector2.INF
var touch_roles: Dictionary = touch132.roles
var ai_controller = preload("res://scripts/core/opponent_ai.gd").new()
var ai_zone = "body"
var ai_lean = .18
var ai_guard = 0.0
var ai_target_y = -212.0
var exchange_log: Array[Dictionary] = []
var ai_rng = RandomNumberGenerator.new()
var ai_fighter_index = 1 # Also permits symmetric QA with the AI on either side.
var last_phase = ""
var sound: SoundBank
var autoplay = false
var demo_seed = 0
var camera: Camera2D
const ChargeSplitView = preload("res://scripts/visual/charge_split126.gd")
var charge_split: ChargeSplitView
var speed_label: Label
var contact_label: Label
var enemy_contact_label: Label
var contact_until = 0
var spur_left = 0.0
var mouse_held = false
var training_zones = false
var pass_connected = false
var camera_pass = 1
var approach_slow = false
var wind: AudioStreamPlayer
var zone_overlay: Node2D
var combat_cues: Node2D
var aim_label: Label
var guard_high = false
const COMBAT_SAFE_RECT = Rect2(16,154,1408,548)
const GUARD_VALUES = [1.0,.43,0.0]
const GUARD_NAMES = ["护头","护胸","护腹"]
const RUNUP_ZOOM = .68
# Convert measured speed to forward framing. The camera moves continuously
# through acceleration, coasting and fatigue without reading the button.
static func run_pressure133(f:Dictionary)->float:
	return smoothstep(Model.TROT_SPEED*.90,Model.GALLOP_SPEED*1.03,float(f.speed))
const DUEL_ENTER_GAP = 1900.0
const DUEL_FULL_GAP = 1200.0
var guard_slot = 1
var guard_buttons: Array[Button] = []
var ui_pointer_held = false
var speed_meter: ProgressBar
var stamina_bar: ColorRect
var fatigue_label: Label
var tactics_label: Label
var input_flash_until = 0
var ready_panel: Control
var runup_panel: Control
var contact_panel: Control
const Brace153=preload("res://scripts/core/shield_support153.gd")
var defence_line153: int = -1
var drill_sight154: Control
var practice = false
var trial_stats143: Dictionary = {}
var trial_label143 := ""
var trial_peak143 := 0.0
var trial_approach143 := -1.0
var trial_reserve143 := -1.0
var learned = {"boost":false,"aim":false,"guard":false,"posture":false}
var practice_guide: Guide
## LEVEL-092: a campaign level supplies the opponent's kit and AI profile.
var level: Dictionary = {}
var aim_revision = 0
var lesson_reported = false
var lesson_result_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	last_visual_time = Time.get_ticks_msec()
	aim_pointer = get_global_mouse_position().clamp(Vector2.ZERO,Vector2(1440,810))
	noise.seed = 421
	noise.frequency = 7.0
	ai_rng.randomize()
	if demo_seed:
		ai_rng.seed = demo_seed+431
	var player_stats = GameState.player_stats()
	if practice and mode=="arena" and level.is_empty() and not trial_stats143.is_empty():
		var face143=player_stats.appearance
		player_stats=trial_stats143.duplicate(true)
		player_stats.appearance=face143
	if level.has("player_stats"):
		var appearance = player_stats.appearance
		player_stats = level.player_stats.duplicate(true)
		player_stats.appearance = appearance
	var enemy_stats = FreeDuel120.opponent_stats(GameState.items,GameState.profile,practice)
	if level.is_empty() and not practice: ai_controller.configure(FreeDuel120.ai_profile(GameState.profile))
	if not level.is_empty():
		enemy_stats = Catalogue.stats(GameState.items,level.equipment)
		if level.has("appearance"):
			enemy_stats.appearance = preload("res://scripts/core/character_appearance.gd").sanitize(level.appearance)
		ai_controller.configure(level.ai)
	if defence_line153>=0:
		player_stats=Brace153.kit(GameState.items)
		player_stats.appearance=GameState.player_stats().appearance
		enemy_stats=Brace153.kit(GameState.items)
		demo_seed=Brace153.SEED
	var house167: Array = level.get("rules167",[])
	if not house167.is_empty():
		player_stats = Rules167.fit(player_stats,house167)
		enemy_stats = Rules167.fit(enemy_stats,house167)
	match_model = Model.new(mode, player_stats, enemy_stats, demo_seed if demo_seed else int(Time.get_ticks_usec()))
	Rules167.begin(match_model,house167)
	if defence_line153>=0:Brace153.begin(match_model)
	_initialize_pointer_aim123()
	if practice_guide: practice_guide.begin_attempt(match_model.fighters[0])
	match_model.fighters[0].guard = GUARD_VALUES[guard_slot]
	match_model.fighters[0].guard_target = GUARD_VALUES[guard_slot]
	match_model._cache_pose(match_model.fighters[0])
	get_window().focus_exited.connect(_on_focus_lost)
	_build_field()
	if staged_startup:
		_show_preparation()
		preparation_frame = Engine.get_process_frames()
		return
	for i in range(2): _build_rider(i)
	_build_battle_details()
	_build_hud()
	_update_hud()
	_finish_presentation()

func _initialize_pointer_aim123() -> void:
	# Until an actual pointer height is supplied, preserve the model's carry angle.
	if match_model!=null and not pointer_height_valid120:
		pointer_aim=float(match_model.fighters[0].aim)

func _build_rider(i: int) -> void:
	var rider = Rider.new()
	rider.fighter = match_model.fighters[i]
	rider.red = i == 1 or int(GameState.profile.region) == 1
	rider.mode = mode
	rider.blood_enabled = GameState.profile.settings.blood
	rider.z_index = 0 if i == 1 else 2
	match_model.fighters[i]["red"] = rider.red
	rider.position = Vector2(float(rider.fighter.x),float(rider.fighter.get("lane_y",0.0)))
	world.add_child(rider)
	# Godot enables overridden _process during READY; disable after attaching.
	rider.set_process(false)
	riders.append(rider)

func _build_battle_details() -> void:
	# A detached rider keeps its mount's effective Z. Draw its main body
	# after that mount so the near thigh does not vanish at the handover.
	# The separate far leg stays at its lower Z; the rail still splits lanes.
	world.move_child(effects,world.get_child_count()-1)
	rail = Node2D.new()
	rail.z_index = 1
	rail.draw.connect(_draw_rail)
	world.add_child(rail)
	zone_overlay = preload("res://scripts/visual/hit_zone_overlay.gd").new()
	zone_overlay.match_model = match_model
	zone_overlay.z_index = 20
	zone_overlay.visible = false
	world.add_child(zone_overlay)
	combat_cues = Cues.new()
	combat_cues.source148=riders[0]
	combat_cues.match_model = match_model
	combat_cues.z_index = 19
	world.add_child(combat_cues)
	# ART-090: helmet sight mask, above the field and below the HUD layer
	# (added before the HUD's CanvasLayer at the same layer index).
	var sight_layer = CanvasLayer.new()
	add_child(sight_layer)
	var sight = preload("res://scripts/visual/helmet_view.gd").new()
	sight.battle = self
	if defence_line153>=0:drill_sight154=sight
	sight_layer.add_child(sight)
	# FEEL-097: bullet-time grade (edge vignette while the moment is held and
	# one soft flash on the freeze), above the field and below the HUD.
	impact_grade = Control.new()
	impact_grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	impact_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	impact_grade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	impact_grade.draw.connect(_draw_impact_grade)
	sight_layer.add_child(impact_grade)
	sound = SoundBank.new()
	sound.enabled = GameState.profile.settings.sound
	sound.music_context = "off"
	add_child(sound)
	effects.rider_landed.connect(func(impact_speed: float):
		if not is_finished and GameState.profile.settings.shake:
			exchange_director.notify_ground132(impact_speed)
		var cue = sound.landing_cue(impact_speed)
		if not cue.is_empty():
			for limited in sound.limit_contact_group([cue]):
				sound.play(limited.cue,limited.db,limited.pitch))
	wind = AudioStreamPlayer.new()
	wind.bus = preload("res://scripts/core/audio_mix.gd").AMBIENCE
	wind.stream = sound.streams.wind_loop
	wind.volume_db = -50
	add_child(wind)
	if sound.enabled:
		wind.play()
	for i in range(riders.size()):
		riders[i].stride_phase = i*1.1
		riders[i].hoof_contact.connect(_on_hoof_contact.bind(i))
		riders[i].armor_motion.connect(_on_armor_motion.bind(i))

func _finish_presentation() -> void:
	_update_views()
	presentation_ready = true
	sound.set_music_context("entrance")
	queue_redraw() # Restore shadows in the first fully revealed frame.
	last_visual_time = Time.get_ticks_msec()
	for rider in riders: rider.set_process(true)
	if is_instance_valid(preparation_layer):
		preparation_layer.hide()
		preparation_layer.queue_free()
		preparation_layer = null
	if preparation_pause_requested: _toggle_pause()

func _advance_preparation() -> void:
	if not staged_startup or preload("res://scripts/core/window_activity.gd").suspended(): return
	var frame = Engine.get_process_frames()
	if frame<=preparation_frame: return
	preparation_frame = frame
	# Explicit frame stages have no suspended coroutine stacks to retain
	# resources when the player closes/restarts part-way through preparation.
	match preparation_stage:
		0, 1: _build_rider(preparation_stage)
		2:
			_build_battle_details()
			_build_hud_top()
		3:
			_build_hud_bottom()
			_update_hud()
		4: _finish_presentation()
	preparation_stage += 1

func _build_field() -> void:
	world = Node2D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.position = Vector2(720,645)
	add_child(world)
	var scenery = CanvasLayer.new()
	scenery.layer = -20
	add_child(scenery)
	backdrop = TextureRect.new()
	backdrop.texture = load(WAR_BACKGROUND) if mode=="war" else BACKGROUND
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.size = Vector2(1600,900)
	backdrop.position = Vector2(-80,-45)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenery.add_child(backdrop)
	camera = Camera2D.new()
	camera.position = Vector2(720,480)
	camera.zoom = Vector2.ONE*.28
	add_child(camera)
	camera.make_current()
	# Allocate the viewport with its scene owner, never for a model-only probe.
	charge_split = ChargeSplitView.new()
	add_child(charge_split)
	charge_split.setup(backdrop.texture)
	effects = FX.new()
	effects.z_index = 10
	effects.blood_enabled = GameState.profile.settings.blood
	world.add_child(effects)
	var ground = StaticBody2D.new()
	ground.position = Vector2(0,22)
	ground.collision_layer = 8
	ground.collision_mask = 4
	var shape = CollisionShape2D.new()
	var rectangle = RectangleShape2D.new()
	rectangle.size = Vector2(12000,20)
	shape.shape = rectangle
	ground.add_child(shape)
	world.add_child(ground)
	track = Node2D.new()
	track.z_index = -3
	track.draw.connect(_draw_track)
	world.add_child(track)
	for lane_y in [-32.0,32.0]:
		var lane_ground = StaticBody2D.new()
		lane_ground.position = Vector2(0,lane_y+22)
		lane_ground.collision_layer = 16 if lane_y<0 else 32
		lane_ground.collision_mask = 4
		var lane_shape = CollisionShape2D.new()
		lane_shape.shape = rectangle.duplicate()
		lane_ground.add_child(lane_shape)
		world.add_child(lane_ground)

func _show_preparation() -> void:
	preparation_layer = CanvasLayer.new()
	preparation_layer.layer = 30
	add_child(preparation_layer)
	var image = TextureRect.new()
	image.texture = load(WAR_BACKGROUND) if mode=="war" else BACKGROUND
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = backdrop.size
	image.position = backdrop.position
	image.mouse_filter = Control.MOUSE_FILTER_STOP
	preparation_layer.add_child(image)
	var panel = UI.panel(preparation_layer,Rect2(540,350,360,86),Color(.045,.08,.065,.96))
	UI.label(panel,"整装待发…",Vector2(35,25),22,UI.GOLD)

func _build_hud() -> void:
	_build_hud_top()
	_build_hud_bottom()

func _build_hud_top() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.theme = UI.theme()
	layer.add_child(hud)
	# Every normal HUD element stays in one of the edge bands. The middle
	# rectangle belongs to the riders, including raised shields and hooves.
	var top = UI.panel(hud,Rect2(0,0,1440,58),Color(.045,.08,.065,.96))
	hud_brand113=UI.label(top,"Lance & Laurel",Vector2(20,6),30,UI.GOLD)
	var title = "跟教练练习" if practice_guide else ("练习场" if practice else (("竞技场" if mode=="arena" else "实战")+" · "+FreeDuel120.NAMES[FreeDuel120.difficulty(GameState.profile)]))
	if not trial_stats143.is_empty():title = "试骑  ·  "+trial_label143+"  ·  不计奖励"
	if not level.is_empty():
		title = str(level.opponent)+"  "+str(level.archetype_name)
	if level.get("expedition",false):
		title = "远征 · 第 %d 战　%s　剩余 %d 命" % [level.number,level.opponent,level.lives]
	hud_context113=UI.label(top,title,Vector2(290,17),17,UI.INK,740)
	pass_label = UI.label(top,"PASS  01 / 03",Vector2(1065,16),20,UI.GOLD)
	if practice_guide:
		lesson_result_button = UI.button(top,"查看练习小结",Rect2(1045,8,210,42),func():lesson_exit_requested.emit())
		lesson_result_button.visible = false
		lesson_result_button.focus_mode = Control.FOCUS_NONE
	var pause_button = UI.button(top,"暂停 Esc",Rect2(1275,8,145,42),_toggle_pause)
	pause_button.focus_mode = Control.FOCUS_NONE
	var status = UI.panel(hud,Rect2(0,58,1440,40),Color(.045,.08,.065,.94))
	hud_status_strip113=status
	tactics_label = UI.label(status,"",Vector2(18,6),18,UI.INK,895)
	speed_label = UI.label(status,"",Vector2(930,8),16,UI.GOLD,490)
	ready_panel = UI.panel(hud,Rect2(0,98,1440,46),Color(.045,.08,.065,.90))
	runup_panel = UI.panel(hud,Rect2(0,98,1440,46),Color(.045,.08,.065,.90))
	runup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	callout = UI.label(hud,"整装待发",Vector2(20,106),23,UI.INK,285)
	subcallout = UI.label(hud,"",Vector2(315,109),18,UI.GOLD,540)
	intermission = UI.label(hud,"",Vector2(870,110),16,UI.INK,550)
	intermission.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	contact_panel = UI.panel(hud,Rect2(0,98,1440,46),Color(.045,.08,.065,.94))
	contact_label = UI.label(contact_panel,"",Vector2(18,10),16,UI.GOLD,690)
	enemy_contact_label = UI.label(contact_panel,"",Vector2(735,10),16,UI.GOLD,685)
	# Both layouts explicitly assign their width; the original label helper
	# otherwise keeps its 690px minimum when switched to compact mode.
	contact_label.custom_minimum_size.x = 0
	enemy_contact_label.custom_minimum_size.x = 0
	callout.custom_minimum_size.x = 0
	for label in [contact_label,enemy_contact_label,tactics_label,speed_label,intermission]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _build_hud_bottom() -> void:
	var bottom = UI.panel(hud,Rect2(0,720,1440,90),Color(.045,.08,.065,.96))
	hud_guard_help113=UI.label(bottom,"右键或 Q 换盾位",Vector2(18,5),16,UI.MUTED)
	guard_buttons.clear()
	for i in range(3):
		var slot = i
		var button = UI.button(bottom,GUARD_NAMES[i],Rect2(18+i*118,752-720,110,44),func():_select_guard(slot))
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		UI.mark_selection(button)
		guard_buttons.append(button)
	var aim_panel = UI.panel(bottom,Rect2(390,8,510,72),Color(.045,.08,.065,0))
	aim_label = UI.label(aim_panel,"",Vector2(12,6),18,UI.INK,486)
	speed_meter = ProgressBar.new()
	speed_meter.position = Vector2(992,777)
	speed_meter.size = Vector2(428,10)
	speed_meter.min_value = 0.0
	speed_meter.max_value = Model.SURGE_SPEED*float(match_model.fighters[0].stats.get("speed",1.0))
	speed_meter.show_percentage = false
	# ProgressBar reserves a font row even when percentages are hidden.
	speed_meter.add_theme_font_size_override("font_size",1)
	speed_meter.visible = true
	var meter_background = UI.box(Color("14251f"),Color("65745b"),2)
	var meter_fill = UI.box(Color("c6a258"),Color("ead09a"),2)
	for meter_style in [meter_background,meter_fill]:
		meter_style.content_margin_top = 0
		meter_style.content_margin_bottom = 0
		meter_style.content_margin_left = 0
		meter_style.content_margin_right = 0
	speed_meter.add_theme_stylebox_override("background",meter_background)
	speed_meter.add_theme_stylebox_override("fill",meter_fill)
	hud.add_child(speed_meter)
	speed_meter.size = Vector2(428,10)
	# EQUIP-067: the horse's condition gets its own gauge and numbers. The old
	# status line held stamina at the end of a trimmed label, so players never
	# saw the horse tire. (Diagnostic readout; may be simplified later.)
	# Plain rects: a second themed ProgressBar grew to its minimum height and
	# covered the readout (equip067-hud01).
	var stamina_back = ColorRect.new()
	stamina_back.position = Vector2(950,750)
	stamina_back.size = Vector2(470,12)
	stamina_back.color = Color("14251f")
	stamina_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(stamina_back)
	stamina_bar = ColorRect.new()
	stamina_bar.position = Vector2(1,1)
	stamina_bar.size = Vector2(468,10)
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_back.add_child(stamina_bar)
	fatigue_label = UI.label(bottom,"",Vector2(950,0),18,UI.INK,470)
	# Pace belongs to the horse area. Drawing it as a child of the older
	# top strip at a bottom-screen offset put it behind this opaque panel.
	speed_label.reparent(bottom)
	fatigue_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint = UI.label(aim_panel,"按住左键催马，松手收速",Vector2(12,48),13,UI.MUTED,486)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_speed_caption113=UI.label(bottom,"速度",Vector2(950,48),13,UI.MUTED,42)
	status_gauges = Status098.new()
	status_gauges.arena = mode=="arena"
	if defence_line153>=0:status_gauges.drill153=Brace153.NAMES[defence_line153]
	status_gauges.name = "CombatStatus"
	status_gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_gauges.size = Vector2(1440,810)
	hud.add_child(status_gauges)
	debug_numbers = UI.label(hud,"",Vector2(18,60),14,UI.INK,1404)
	debug_numbers.visible = false
	fall_badge137=Control.new()
	fall_badge137.name="LocalRiderPin"
	fall_badge137.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(fall_badge137)
	fall_badge137.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fall_badge137.hide()
	fall_badge137.draw.connect(_draw_fall_badge137)

# Bodies can leave the saddle in either order and pass through one another.
# Project the painted sternum, never a horse, lane, event order or screen side.
func _fall_pin137(actors:Array)->Dictionary:
	if actors.size()!=2:return {}
	var mine=null
	var other=null
	for actor in actors:
		if not is_instance_valid(actor):return {}
		if actor.fighter_index137==0:mine=actor
		if actor.fighter_index137==1:other=actor
	if mine==null or other==null or not is_instance_valid(mine.visual):return {}
	var pose:Dictionary=mine.visual.detached_pose
	if not pose.has("torso_transform"):return {}
	var to_hud:=fall_badge137.get_global_transform_with_canvas().affine_inverse()
	var torso:Transform2D=to_hud*mine.visual.get_global_transform_with_canvas()*pose.torso_transform
	var anchor:=torso*Vector2(0,-43)
	# Clear the whole silhouette, including the boots after the torso rolls
	# horizontal. Prefer the space below the local rider, away from the far
	# lane. Ease toward the outside before the bottom HUD limits that space.
	var safe:=combat_safe_rect().grow(-26)
	var body_rect:Rect2=to_hud*mine.get_canvas_transform()*mine.world_body_rect()
	var margin:=body_rect.grow(28.0)
	var edge:=smoothstep(safe.end.y-44.0,safe.end.y,margin.end.y)
	var lead:=anchor.x+98.0
	var outside:=maxf(lead,margin.end.x+1.0)
	var centre:=Vector2(lerpf(lead,outside,edge),margin.end.y+1.0).clamp(safe.position,safe.end).round()
	if margin.has_point(centre):
		# The bottom right corner may have room only to the left or above.
		if margin.position.x>safe.position.x+1:
			centre.x=floorf(margin.position.x-1.0)
		else:
			centre.y=maxf(safe.position.y,floorf(margin.position.y-1.0))
	return {"anchor":anchor,"centre":centre}

func _draw_fall_badge137()->void:
	var pin:=_fall_pin137(effects.bodies)
	if pin.is_empty():return
	var c:=fall_badge137
	var anchor:Vector2=pin.anchor
	var centre:Vector2=pin.centre
	var ink:=Color("081a18")
	var gold:=Color("ffe19b")
	var tip:=anchor+anchor.direction_to(centre)*8.0
	c.draw_line(centre,tip,ink,5)
	c.draw_line(centre,tip,gold,2)
	c.draw_arc(anchor,8,0,TAU,24,ink,5)
	c.draw_arc(anchor,8,0,TAU,24,gold,2)
	var border:=Transform2D(0,centre)*PackedVector2Array([Vector2(-21,-18),Vector2(21,-18),Vector2(21,9),Vector2(0,22),Vector2(-21,9),Vector2(-21,-18)])
	c.draw_colored_polygon(border,Color("095351"))
	c.draw_polyline(border,ink,6)
	c.draw_polyline(border,gold,2)
	c.draw_string(hud.get_theme_default_font(),centre+Vector2(-20,8),UI.Lingo.say("你"),HORIZONTAL_ALIGNMENT_CENTER,40,23,Color("fff4cd"))

func combat_safe_rect() -> Rect2:
	return COMBAT_SAFE_RECT

func _pointer_over_hud(point: Vector2) -> bool:
	# Keep-aspect windows can deliver negative / oversized logical X for side bars.
	return point.x<0.0 or point.x>=1440.0 or point.y<COMBAT_SAFE_RECT.position.y or point.y>=720.0 or (paused and is_instance_valid(pause_panel) and pause_panel.get_global_rect().has_point(point))

func _physics_process(delta: float) -> void:
	var trace_started = Trace099.begin()
	_physics_measured106(delta)
	Trace099.measure("battle_physics",trace_started)

func _physics_measured106(delta: float) -> void:
	if not presentation_ready: return
	if preload("res://scripts/core/window_activity.gd").suspended():
		return
	if paused or is_finished:
		return
	if match_model.phase=="ended":
		# A terminal state can be queued outside step() (e.g. a scripted end).
		# Stop controls, but still deliver the pending result exactly once.
		effects.advance_terminal135(match_model,delta)
		_consume_events(match_model.drain_events())
		_update_views()
		return
	var lean = 0.0
	if GameState.profile.settings.mouse_only:
		lean = wheel_lean
	else:
		lean = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	if touch_roles.find_key("lean")!=null:
		lean = touch_lean
	if absf(lean)>.3:learned.posture = true
	var boost = _boost_requested132()
	if boost:learned.boost = true
	_pace_controls137(Engine.get_process_frames(),delta,lean,boost)

# Bursts can arrive in successive frames. Pay old controls first and count
# this work against the same four-step presentation budget. A burst during
# recovery must not turn eight engine callbacks into ten mounted solves.
# Preserve every 120 Hz sample. The queue is only for distant approaches,
# and tapers to zero well before the contact camera or any sweep.
const WORK_PER_FRAME137:=4
const MAX_WAIT137:=8
var pending137:Array=[]
var frame137:=-1
var work137:=0
var delayed137:=0
var repaid137:=0

func _pace_controls137(frame:int,delta:float,lean:float,boost:bool)->void:
	var fresh:=frame!=frame137
	if fresh:
		frame137=frame
		work137=0
		for i in range(mini(2,pending137.size())):_replay_step137()
	if work137>=WORK_PER_FRAME137 or not pending137.is_empty():
		var capacity:=0
		if match_model.phase=="charge" and not practice and not practice_guide and not match_model.time_effect_active and absf(delta-1.0/120.0)<.000001:
			var gap:=float(match_model.fighters[1].x)-float(match_model.fighters[0].x)
			capacity=clampi(floori((gap-1650.0)/55.0),0,MAX_WAIT137)
		# If pressure persists, prefer a complete control history over a
		# guaranteed CPU budget. Never let a new sample overtake the oldest.
		if work137<WORK_PER_FRAME137 and not pending137.is_empty():_replay_step137()
		while not pending137.is_empty() and pending137.size()>=capacity:_replay_step137()
		if capacity>0 and (work137>=WORK_PER_FRAME137 or not pending137.is_empty()):
			pending137.append([delta,lean,boost,guard_slot,pointer_aim,pointer_height_valid120,pointer_height120])
			delayed137+=1
			return
	work137+=1
	_riding_step137(delta,lean,boost,guard_slot,pointer_aim,pointer_height_valid120,pointer_height120,true)

func _replay_step137()->void:
	var old:Array=pending137.pop_front()
	_riding_step137(old[0],old[1],old[2],old[3],old[4],old[5],old[6],false)
	repaid137+=1
	work137+=1

func _riding_step137(delta:float,lean:float,boost:bool,slot:int,aim:float,has_height:bool,height:float,current:bool)->void:
	if match_model.phase=="ended":
		effects.advance_terminal135(match_model,delta)
		_consume_events(match_model.drain_events())
		_update_views()
		return
	# Convert world height against this tick's hand, never against a future
	# pose. Replaying an older sample must not change the live cursor.
	var fighter=match_model.fighters[0]
	if has_height:
		aim=Model.aim_for_height122(fighter,height)
		if current:pointer_aim=aim
	if autoplay:
		var target = Model.head_position(match_model.fighters[1])
		aim = Model.aim_for_height122(fighter,target.y)
		boost = true
		lean = 0.15
	if defence_line153>=0:
		Brace153.controls(match_model,0,lean,GUARD_VALUES[slot],delta,Brace153.LINES[defence_line153])
	else:
		match_model.set_controls(0,aim,lean,boost,delta,GUARD_VALUES[slot])
		_update_ai(delta)
	match_model.time_effect_active = bool(exchange_state.impact_active)
	match_model.step(delta)
	if not trial_stats143.is_empty() and match_model.phase=="charge":
		trial_peak143=maxf(trial_peak143,float(fighter.speed))
		# Read once at the approach line, even if the lance subsequently
		# misses. The run-out and recovery between passes would bias this.
		if trial_approach143<0.0 and match_model.pass_number==1:
			var gap143: float=match_model.fighters[1].x-fighter.x
			if gap143<Model.lance_length(fighter)+90.0:
				trial_approach143=float(fighter.speed)
				trial_reserve143=float(fighter.stamina)
	var events = match_model.drain_events()
	if practice_guide:
		practice_guide.observe(fighter,match_model.phase,delta,{"boost":boost,"aim":aim,"aim_revision":aim_revision,"guard":slot,"lean":lean},events)
		if practice_guide.complete() and not lesson_reported:
			lesson_reported = true
			lesson_completed.emit()
	_consume_events(events)
	_update_views()

func _exchange_context() -> Dictionary:
	var a: Dictionary = match_model.fighters[0]
	var b: Dictionary = match_model.fighters[1]
	return {"phase":match_model.phase,"pass_id":match_model.pass_number,
		"gap":float(b.x)-float(a.x),"closing_speed":float(a.speed)+float(b.speed),
		"reach":maxf(Model.lance_length(a),Model.lance_length(b))+35.0,
		"slow_motion":bool(GameState.profile.settings.get("slow_motion",true))}

func _advance_exchange(real_delta: float) -> void:
	exchange_state = exchange_director.advance(real_delta,_exchange_context())
	approach_slow = exchange_state.state=="approach"
	pass_connected = bool(exchange_state.pass_connected)
	Engine.time_scale = 1.0 if is_finished else float(exchange_state.scale)

func _consume_events(events: Array) -> void:
	if events.is_empty():
		return
	# Aggregate a physics step before consuming it: simultaneous shield/body
	# contacts cannot shorten each other's hold or restart the same exchange.
	var prior_state = str(exchange_state.state)
	exchange_director.notify_contacts(events)
	_advance_exchange(0.0)
	if prior_state!="contact" and exchange_state.state=="contact":
		contact_first_frame_pending = true
		camera_impact_age = 0.0
		camera_impact_strength = -1.0
		camera_impact_attacker = 2147483647
		shake = 0.0
		impact_kick = Vector2.ZERO
	for event in events:
		_handle_event(event)
	_load_camera_impulse(events)

func _load_camera_impulse(events: Array) -> void:
	# A batch has one dominant visual impulse. Opposite simultaneous contacts
	# must not cancel on screen; ties are stable, independent of event order.
	for event in events:
		if event.get("type","")!="hit": continue
		var strength = clampf(Exchange.contact_strength(event),.15,1.0)
		# FEEL-097: an unhorsing blow is always the full jolt.
		if bool(event.get("unseated",event.get("ko",false))):
			strength = 1.0
		var attacker = int(event.attacker)
		if strength<camera_impact_strength or (strength==camera_impact_strength and attacker>=camera_impact_attacker): continue
		camera_impact_strength = strength
		camera_impact_attacker = attacker
		var direction = int(match_model.fighters[attacker].direction)
		# FEEL-097: the jolt follows both riders' momentum. A symmetric head-on
		# meeting stops both masses dead: mostly a vertical crunch. When one
		# rider is much faster, the pair's momentum carries through the blow
		# and the frame is thrown sideways in the faster rider's direction.
		var drift = Exchange.momentum(event,direction)
		var carry = clampf(absf(drift)*1.8,0.0,1.0)
		var lateral = signf(drift) if absf(drift)>.05 else float(direction)
		# Logical screen pixels, converted at the current zoom during rendering.
		var drive=pow(strength,1.6)
		shake = lerpf(3.0,16.0,drive)
		impact_kick = Vector2(lateral*lerpf(6.0,42.0,drive)*lerpf(.69,1.0,carry),-lerpf(2.0,16.0,drive)*(1.0-.6*carry))
		impact_drift = drift
		impact_life = lerpf(.34,.69,strength)
		impact_frequency = lerpf(7.0,4.2,strength)
		_rumble(strength,carry)

func _rumble(strength: float, carry: float) -> void:
	# FEEL-097: controller rumble alongside the camera jolt, same switch.
	if not GameState.profile.settings.shake or "--test-profile" in OS.get_cmdline_user_args():
		return
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device,lerpf(.15,.55,strength),lerpf(.25,1.0,strength)*lerpf(1.0,.8,carry),lerpf(.14,.34,strength))

func _contact_camera_offset() -> Vector2:
	if not GameState.profile.settings.shake or camera_impact_age>=impact_life:
		return Vector2.ZERO
	var age = camera_impact_age
	var strength = clampf(camera_impact_strength,.15,1.0)
	# Heavier strikes ring longer and lower; a tap is a short, fine buzz.
	var envelope = exp(-lerpf(8.0,5.0,strength)*age)*(1.0-smoothstep(impact_life*.72,impact_life,age))
	var rate = lerpf(85.0,55.0,strength)
	var vibration = Vector2(noise.get_noise_1d(age*rate),noise.get_noise_1d(age*rate+100.0))*shake*.35
	# One push along the incoming line, then a smaller counter-stroke.
	# A long sine train made the mount shake even after the blow had passed.
	var phase=age*impact_frequency
	var recoil=cos(minf(phase,1.0)*TAU)*(1.0-smoothstep(.46,1.0,phase))
	var screen_offset = (impact_kick*recoil+vibration)*envelope
	# The pair's net momentum then carries the frame a little after the jolt.
	screen_offset.x += impact_drift*lerpf(6.0,22.0,strength)*smoothstep(0.0,.18,age)*(1.0-smoothstep(impact_life*.6,impact_life,age))
	return screen_offset/maxf(.01,camera.zoom.x)

func _on_hoof_contact(leg_index: int, rider_index: int) -> void:
	if paused or match_model.phase!="charge":
		return
	var fighter = match_model.fighters[rider_index]
	var pace = clampf((float(fighter.speed)-Model.TROT_SPEED)/(Model.GALLOP_SPEED-Model.TROT_SPEED),0,1)
	var pose: Dictionary
	if riders[rider_index].leg_poses.size()==4:
		pose = riders[rider_index].leg_poses[leg_index]
	else:
		pose = riders[rider_index].Gait.leg(leg_index,riders[rider_index].stride_phase,float(fighter.speed),true)
	# ANIM-091: a driving launch throws more dirt back off the hinds; a check
	# makes the sitting hind hooves skid, spraying dirt forward.
	var drive = float(fighter.get("motion_drive",0.0))
	var hoof_point = Vector2(float(fighter.x)+pose.foot.x*int(fighter.direction),float(fighter.lane_y)+pose.foot.y)
	var push = clampf(drive,0,1)*(1.0 if leg_index<2 else .4)
	effects.dust(hoof_point,int(fighter.direction),clampf(pace+.65*push,0,1))
	if drive<-.35 and leg_index<2:
		effects.dust(hoof_point,-int(fighter.direction),clampf(-drive,0,1)*.7)
	var accent=1.5*push if leg_index<2 else 0.0
	sound.play("hoof",lerpf(-28,-10.5,pace)+accent-(6 if rider_index==1 else 0),(.88 if leg_index<2 else 1.06)*lerpf(1.04,.91,pace))

func _on_armor_motion(strength: float, rider_index: int) -> void:
	if paused or match_model.phase!="charge" or not sound: return
	var fighter = match_model.fighters[rider_index]
	if fighter.get("ko",false) or fighter.get("dead",false): return
	var cue = sound.movement_cue(fighter.stats,strength,rider_index!=0)
	if not cue.is_empty(): sound.play(cue.cue,cue.db,cue.pitch)

func _practice_coach_waits122() -> bool:
	if practice_guide==null or practice_guide.step!=7 or not bool(match_model.fighters[ai_fighter_index].acted): return false
	# Step seven may finish after this pass's coach attack was suppressed.
	# Describe that state; never clear acted to invent a second attack.
	for event in exchange_log:
		if event.get("type","")=="hit" and int(event.get("attacker",-1))==ai_fighter_index and int(event.get("pass",0))==match_model.pass_number: return false
	return true

func _update_ai(delta: float) -> void:
	if practice_guide and not practice_guide.coach_attacks():
		# An explicit non-attacking coach in guided practice only. The real
		# lance rises with its ordinary motor; competitive stats stay unchanged.
		match_model.set_controls(ai_fighter_index,-.68,0.0,false,delta,1.0 if practice_guide.step==6 else .43)
		match_model.fighters[ai_fighter_index].acted = true
		ai_guard = 1.0 if practice_guide.step==6 else .43
		return
	var difficulty = 0 if practice else int(GameState.profile.settings.difficulty)
	var decision = ai_controller.update(match_model,ai_fighter_index,difficulty,delta,ai_rng,practice)
	ai_zone = decision.zone
	ai_guard = decision.guard
	ai_lean = decision.lean
	ai_target_y = decision.target_y
func _handle_event(event: Dictionary) -> void:
	if match_model.fighters[0].has("knack164") and event.type in ["hit","knack"]:
		var told164 = Journey164.knack_text(event,0)
		if not told164.is_empty():
			knack_told164 = told164
			# Between passes leave time to read which cards are ready as well.
			knack_until164 = Time.get_ticks_msec()+(800 if event.type=="knack" and Journey164.armed_text(match_model.fighters[0],match_model.pass_number)!="" else 2100)
	match str(event.type):
		"hit":
			var recorded = event.duplicate(true)
			recorded["pass"] = match_model.pass_number
			exchange_log.append(recorded)
			pass_connected = true
			# In the single-contact lesson the strike is now fixed. Reveal the
			# pelvis and stirrups during recovery without changing live defence.
			if is_instance_valid(drill_sight154) and not paused:
				drill_sight154.create_tween().tween_property(drill_sight154,"modulate:a",0.0,.20)
			var index = int(event.defender)
			var strength = clampf(Exchange.contact_strength(event),.15,1.0)
			riders[index].receive_impact(strength,event.zone=="shield")
			riders[index].receive_contact(event)
			riders[int(event.attacker)].receive_lance_contact(strength)
			# Resolve depth on the actual shield, without overwriting the
			# exchange log or the world-space impulse passed into the body.
			var shown=event
			var striker=riders[int(event.attacker)]
			striker.guard_target148=Vector2.ZERO
			striker.tip_offset148=Vector2.ZERO
			striker.strike_age148=INF
			striker.guard_age148=INF
			if event.zone!="shield" and not event.broke and not striker.fighter.broken:
				striker.strike_age148=0.0
				striker.strike_vector148=Vector2(event.position)-Model.hand_position(striker.fighter)
				striker.strike_roll148=(-1.0 if event.zone=="head" else 1.0)*lerpf(.055,.22,strength)
			if event.zone=="shield":
				shown=event.duplicate()
				var target=match_model.fighters[index]
				var shift=Rider.guard_offset148(target)+Rider.rim_delta155(target,event.get("contact_local",Vector2.ZERO))
				shown.position=Model.shield_transform(target)*Vector2(event.contact_local)+shift if event.has("contact_local") else Vector2(event.position)+shift
				shown.guard_offset148=shift
				if event.broke and event.has("break_hand"):
					var vector=(shown.position-Vector2(event.break_hand))*Vector2(event.break_direction,1)
					shown.break_angle=vector.angle()
					shown.break_reach=vector.length()
				elif not event.broke:
					striker.tip_offset148=shown.position-Model.tip_position(striker.fighter)
					striker.guard_local148=event.get("contact_local",Vector2.ZERO)
					striker.guard_age148=0.0
					var sign_y=1.0 if striker.guard_local148.y>12.0 else -1.0
					striker.slip148=sign_y*lerpf(54.0,118.0,strength)
			effects.hit(shown.position,int(match_model.fighters[int(event.attacker)].direction),event.damage,event.zone=="shield",event.broke,event.zone,strength,shown)
			if bool(event.get("shield_broke",false)):
				effects.break_shield(match_model.fighters[index],shown)
			# FEEL-097: a horse knocked back onto its haunches skids its hinds,
			# spraying dirt forward; the slower horse of the pair skids hardest.
			for jolted in [int(event.attacker),index]:
				var mount: Dictionary = match_model.fighters[jolted]
				var skid = clampf(float(mount.get("reaction_horse_velocity",0.0))/10.0,0.0,1.0)
				if skid>.25:
					var facing = int(mount.direction)
					var hinds = Vector2(float(mount.x)-facing*50.0,float(mount.get("lane_y",0.0))+12.0)
					effects.dust(hinds,-facing,skid)
					effects.dust(hinds,facing,skid*.6)
			if event.broke:
				effects.break_lance(shown,mode,match_model.fighters[int(event.attacker)].stats)
			var now = Time.get_ticks_msec()
			contact_audio.append(sound.impact_cue(event,match_model.fighters[index].stats))
			if event.broke:
				contact_audio.append(sound.break_cue(event))
			var hit_text = ("你命中 · " if int(event.attacker)==0 else "对手命中 · ")+Cues.contact_name(event)
			if bool(event.get("glanced",false)):
				hit_text += " · 擦偏"
			if bool(event.get("unseated",event.ko)):
				hit_text += " · 落马"
			elif event.ko:
				hit_text += " · 阵亡" if event.dead else " · 失去战斗能力"
			elif event.zone!="shield" and (not event.has("head_outcome") or training_zones):
				hit_text += (" · 重击" if float(event.impulse)>=70.0 else " · 命中") if not training_zones else " · 冲击 %d" % roundi(event.impulse)
				if float(event.get("support",1.0))<.70:
					hit_text += " · 失稳"
			if event.get("shield_broke",false):
				hit_text += " · 盾已破损"
			if now>=contact_until:
				for label in [contact_label,enemy_contact_label]:
					label.text = ""
					for key in ["debug_hit","compact_hit","display_debug"]:
						if label.has_meta(key): label.remove_meta(key)
			# A hit belongs beside the RECEIVING rider's life bar and body map.
			var actual_label = contact_label if int(event.defender)==0 else enemy_contact_label
			if actual_label.has_meta("diagnostic_notice113"):actual_label.remove_meta("diagnostic_notice113")
			var debug_hit = hit_text+"  冲击 %.1f  损伤 %.1f" % [float(event.impulse),float(event.damage)]
			actual_label.set_meta("debug_hit",debug_hit)
			actual_label.set_meta("compact_hit",Status098.contact_text(event))
			actual_label.set_meta("display_debug",_show_detailed_combat113())
			actual_label.text = debug_hit if _show_detailed_combat113() else Status098.contact_text(event)
			actual_label.add_theme_color_override("font_color",Cues.contact_color(event))
			contact_until = now+2100
			if bool(event.get("unseated",event.ko)):
				effects.fall(match_model.fighters[index],int(match_model.fighters[int(event.attacker)].direction),event,riders[index],match_model.take_body115(index))
		"unseat":
			var index = int(event.defender)
			var recorded = event.duplicate(true)
			recorded["pass"]=match_model.pass_number
			exchange_log.append(recorded)
			var label = contact_label if index==0 else enemy_contact_label
			if label.has_meta("diagnostic_notice113"):label.remove_meta("diagnostic_notice113")
			var brief = Status098.contact_text(event)
			label.set_meta("compact_hit",brief)
			label.set_meta("debug_hit",brief+" · 鞍座支撑已失去")
			label.set_meta("display_debug",_show_detailed_combat113())
			label.text=brief
			label.add_theme_color_override("font_color",Color("e0ae59"))
			contact_until=Time.get_ticks_msec()+2100
			effects.fall(match_model.fighters[index],int(event.direction),event,riders[index],match_model.take_body115(index))
		"charge":
			sound.fade_entrance()
			sound.play("horn",-10)
		"end":
			sound.fade_entrance()
			terminal_at = Time.get_ticks_msec()
			# This begins the terminal presentation, not the financial settlement.
			# A second body may still lose support from the committed exchange.
			# Emit the final result once below, after that continuous motion.
		"rerack":
			camera_impact_age = 1.0
			camera_impact_strength = -1.0
			shake = 0.0
			impact_kick = Vector2.ZERO
			for rider in riders:
				rider.visible = true

func _process(delta: float) -> void:
	var trace_started=Trace099.begin()
	_process_measured099(delta)
	Trace099.measure("battle_process",trace_started)

func _process_measured099(delta: float) -> void:
	if not presentation_ready:
		_advance_preparation()
		return
	var now = Time.get_ticks_msec()
	if preload("res://scripts/core/window_activity.gd").suspended():
		last_visual_time = now
		return
	var elapsed = maxf(0.0,float(now-last_visual_time)/1000.0)
	var real_delta = minf(elapsed,.1)
	last_visual_time = now
	if not paused:
		var fresh_contact = not contact_audio.is_empty()
		# Start the contact's wall-clock budget at its first displayed frame.
		# A long pre-hit frame or synchronous result save must not consume
		# the whole hold before the player has seen that actual collision.
		_advance_exchange(0.0 if contact_first_frame_pending else elapsed)
		contact_first_frame_pending = false
		sound.set_movement_duck(float(exchange_state.audio_duck))
		sound.advance_music(elapsed,float(exchange_state.audio_duck))
		# Start the short attack beside its visible frame, after any synchronous
		# result persistence. Keep hit rules and rewards in the physics step.
		for cue in sound.limit_contact_group(contact_audio):
			sound.play(cue.cue,cue.db,cue.pitch)
		contact_audio.clear()
		_update_camera(real_delta,now)
		if terminal_at>0 and not bool(exchange_state.hitstop) and not is_finished:
			# Keep riding out until the results cover the arena. Cutting off
			# at 1.4s snapped a galloping horse into its standing pose.
			departure_elapsed += delta
			for fighter in match_model.fighters:
				fighter.gait_moving = float(fighter.speed)>.5
				if fighter.gait_moving and not bool(fighter.get("physics115",false)):
					fighter.gait_phase += delta*TAU*Model.Gait.frequency(float(fighter.speed))
		# FIX-104: retain impact/flight, then reach the result promptly. No pose
		# snapping or body removal when the wall-clock presentation budget ends.
		if terminal_at > 0 and now-terminal_at>1800 and not bool(exchange_state.impact_active) and (effects.falls_settled() or now-terminal_at>3600) and not is_finished:
			is_finished = true
			effects.single_clock135=false
			_clear_touch()
			Engine.time_scale = 1.0
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			finished.emit(match_model.result.duplicate(true))
		# Accumulate only unpaused time. Absolute wall-clock noise jumped phase
		# after pause; the former decay also ended before the loaded pose was read.
		if not fresh_contact:
			camera_impact_age += elapsed
		if wind and match_model:
			var pace = clampf((float(match_model.fighters[0].speed)-Model.TROT_SPEED)/(Model.GALLOP_SPEED-Model.TROT_SPEED),0,1)
			var duck = float(exchange_state.audio_duck)
			var wind_target = lerpf(-40,-10,pace*pace)-duck*21.0 if match_model.phase=="charge" else -50.0
			wind.volume_db = lerpf(wind.volume_db,wind_target,1-exp(-real_delta*(24.0 if duck>.3 else 7.0)))
			var pitch_target = lerpf(.80,1.22,pace)*lerpf(1.0,.62,duck)
			wind.pitch_scale = lerpf(wind.pitch_scale,pitch_target,1-exp(-real_delta*12.0))
	if camera:
		var ground_px=exchange_director.advance_ground132(elapsed,GameState.profile.settings.shake and not is_finished)
		if not GameState.profile.settings.shake:
			camera.offset = Vector2.ZERO
		elif not paused:
			var offset = _contact_camera_offset()
			offset.y+=ground_px/maxf(.01,camera.zoom.y)
			camera.offset = _safe_camera_offset(offset)
		camera.force_update_scroll()
		_update_scenery115()
	if match_model and match_model.phase == "ended" and world:
		_update_views()
	_advance_occlusion117(real_delta)
	_update_hud()
	fall_badge137.visible=effects.bodies.size()==2 and not paused and not is_finished
	if fall_badge137.visible:fall_badge137.queue_redraw()
	if is_instance_valid(impact_grade):
		impact_grade.queue_redraw()
	queue_redraw()

func _draw_ground_rush133() -> void:
	if not presentation_ready or not match_model or match_model.phase!="charge":return
	var f:Dictionary=match_model.fighters[0]
	var gap=float(match_model.fighters[1].x)-float(f.x)
	# The near track crosses the field faster than the rail and the stand.
	# Anchor it to distance so pausing or braking also stops the flow. Leave
	# the horse, both hands, HUD and the shared close-up entirely clear.
	var amount=run_pressure133(f)*smoothstep(740.0,1450.0,gap)
	if amount<.01:return
	var size=impact_grade.size
	var feet:Vector2=world.get_global_transform_with_canvas()*Vector2(f.x,float(f.lane_y)+12)
	var track_y=minf(size.y*.858,feet.y+17)
	for i in 16:
		var near=bool(i%2)
		var travel=(float(f.x)+Model.START_X)*(1.75 if near else 1.13)
		var x=fposmod(211.0*i+57.0*(i%3)-travel,size.x+210.0)-130.0
		var strength=amount*smoothstep(122,240,absf(x-feet.x))
		if strength<.03:continue
		var y=track_y+float(i*7%13)+(9 if near else -6)
		var length=(24.0+float(i*19%44))*(1.5 if near else .9)*(.45+.55*amount)
		var dark=Color(.40,.21,.08,.55*strength)
		var light=Color(1.0,.84,.51,.69*strength)
		impact_grade.draw_rect(Rect2(x,y,length,3 if near else 2),dark)
		impact_grade.draw_rect(Rect2(x+length*.34,y-2,length*.79,2),light)
		if i%3==0:
			impact_grade.draw_rect(Rect2(x+length,y-5,8,4),dark)

static var vignette159: GradientTexture2D
static func _impact_vignette159() -> GradientTexture2D:
	if vignette159==null:
		var falloff = Gradient.new()
		falloff.offsets = PackedFloat32Array([0.0,.55,.80,1.0])
		falloff.colors = PackedColorArray([Color(.03,.02,.02,0),Color(.03,.02,.02,0),Color(.03,.02,.02,.16),Color(.03,.02,.02,.46)])
		vignette159 = GradientTexture2D.new()
		vignette159.gradient = falloff
		vignette159.width = 256
		vignette159.height = 144
		vignette159.fill = GradientTexture2D.FILL_RADIAL
		vignette159.fill_from = Vector2(.5,.5)
		vignette159.fill_to = Vector2(1.0,1.0)
	return vignette159

func _draw_impact_grade() -> void:
	_draw_ground_rush133()
	# FEEL-097: frames the held moment. Edge bands darken the arena while the
	# exchange is in bullet time (deeper for heavier strikes and an unhorsing),
	# and the freeze opens with one soft flash. No strobe, HUD left untouched.
	if not bool(exchange_state.get("impact_active",false)):
		return
	var state = str(exchange_state.get("state","runup"))
	var strength = clampf(float(exchange_state.get("strength",0.0)),0.0,1.0)
	var weight = 1.0-float(exchange_state.get("release",0.0)) if state=="release" else 1.0
	var amount = weight*lerpf(.35,1.0,strength)*(1.15 if bool(exchange_state.get("ko",false)) else 1.0)
	# VIEW-159: one continuous falloff over the whole arena. The old inset
	# bands stopped short of the screen edge and read as a drawn rectangle.
	var area = Rect2(Vector2.ZERO,impact_grade.size)
	impact_grade.draw_texture_rect(_impact_vignette159(),area,false,Color(1,1,1,amount))
	if state=="contact":
		var flash = (1.0-smoothstep(0.0,.09,float(exchange_state.get("stage_elapsed",0.0))))*lerpf(.08,.20,strength)
		if flash>.002:
			impact_grade.draw_rect(area,Color(1.0,.97,.88,flash))

func _safe_camera_offset(offset: Vector2) -> Vector2:
	# Camera offsets bypass position framing. Bound the final kick as well,
	# so a raised shield or hoof cannot briefly cross into a HUD band.
	var mounted_bounds = _mounted_vertical_bounds()
	var bounds = Vector2(camera_subject_bounds.position.y,camera_subject_bounds.end.y) if camera_subject_bounds.has_area() else mounted_bounds
	var safe = COMBAT_SAFE_RECT.grow(-2)
	var center_y = get_viewport_rect().size.y*.5
	var lower = bounds.y-(safe.end.y-center_y)/camera.zoom.y-camera.position.y
	var upper = bounds.x-(safe.position.y-center_y)/camera.zoom.y-camera.position.y
	if lower<=upper:
		offset.y = clampf(offset.y,lower,upper)
	if camera_subject_bounds.has_area():
		var center_x = get_viewport_rect().size.x*.5
		var left = camera_subject_bounds.end.x-(safe.end.x-center_x)/camera.zoom.x-camera.position.x
		var right = camera_subject_bounds.position.x-(safe.position.x-center_x)/camera.zoom.x-camera.position.x
		if left<=right: offset.x=clampf(offset.x,left,right)
	return offset

func _update_camera(real_delta: float, now: int) -> void:
	if not match_model or not camera:
		return
	if camera_pass!=match_model.pass_number:
		camera_pass = match_model.pass_number
		pass_connected = false
	var a = float(match_model.fighters[0].x)
	var b = float(match_model.fighters[1].x)
	var separation = absf(b-a)
	var before_crossing = a<b
	# Establish both riders before the start. During the long run-up follow
	# the player at a stable scale, so world-fixed posts/ground convey speed.
	# Return to a two-rider frame BEFORE the 1100-unit aiming commitment.
	var desired_zoom = .28
	var center_x = 720+(a+b)*.5
	if match_model.phase=="ready":
		# Settle into the run-up framing before the horse starts. Otherwise
		# camera travel on the first spur is mistaken for acceleration.
		var settle = 1.0-smoothstep(.25,1.35,float(match_model.phase_time))
		desired_zoom = lerpf(.28,RUNUP_ZOOM,settle)
		center_x = lerpf(center_x,720+a+450.0/desired_zoom,settle)
	elif match_model.phase=="charge" and before_crossing:
		var duel = 1.0-smoothstep(DUEL_FULL_GAP,DUEL_ENTER_GAP,separation)
		var duel_zoom = clampf(1120.0/(separation+300.0),.44,1.65)
		desired_zoom = lerpf(RUNUP_ZOOM,duel_zoom,duel)
		var follow_x = 720+a+450.0/desired_zoom
		center_x = lerpf(follow_x,720+(a+b)*.5,duel)
	elif match_model.phase in ["charge","turn","ended"]:
		desired_zoom = clampf(1120.0/(separation+300.0),.44,1.65)
	var fall_rect = _fall_camera_rect()
	var fall_weight = smoothstep(.06,.48,float(now-terminal_at)/1000.0) if fall_rect.has_area() else 0.0
	if terminal_at>0:
		desired_zoom = 1.6 if now-terminal_at<850 else 1.05
		if fall_rect.has_area():
			center_x = lerpf(center_x,fall_rect.get_center().x,fall_weight)
			desired_zoom = lerpf(desired_zoom,2.10 if bool(exchange_state.impact_active) else 1.70,fall_weight)
	# The contact lies on an actual swept hit. Bias horizontally toward it;
	# keep the full mounted vertical silhouette and both riders in frame.
	var focus_weight = float(exchange_state.focus_weight)
	if focus_weight>0.0 and fall_weight<1.0:
		var focus_x = world.position.x+Vector2(exchange_state.focus).x
		center_x = lerpf(center_x,clampf(focus_x,720+(a+b)*.5-75,720+(a+b)*.5+75),focus_weight*.65*(1.0-fall_weight))
	# A horizontal close-up must also fit the whole mounted silhouette.
	# This stable vertical envelope includes helmet decoration, raised shield,
	# the larger gait phases, both lanes and a small strip below all hooves.
	# Keeping the envelope independent of the current stride avoids chasing
	# the horse's bob with the camera and cancelling its visible movement.
	var vertical_bounds = _mounted_vertical_bounds()
	if fall_rect.has_area():
		vertical_bounds = vertical_bounds.lerp(Vector2(fall_rect.position.y,fall_rect.end.y),fall_weight)
	camera_subject_bounds = Rect2(Vector2(fall_rect.position.x,vertical_bounds.x),Vector2(fall_rect.size.x,vertical_bounds.y-vertical_bounds.x)) if fall_rect.has_area() else Rect2()
	# Reserve a real screen-space margin for the impact vibration as well as
	# helmet/hoof framing. The HUD remains outside the moving world canvas.
	var safe = COMBAT_SAFE_RECT.grow(-14)
	var zoom_limit = safe.size.y/maxf(1.0,vertical_bounds.y-vertical_bounds.x)
	if fall_rect.has_area(): zoom_limit=minf(zoom_limit,safe.size.x/maxf(1.0,fall_rect.size.x))
	# Reserve a quarter-scale push for an actual hit. A 7% reserve vanished
	# against the ordinary approach zoom, making contact look no larger.
	if match_model.phase=="charge" and before_crossing and not pass_connected:
		desired_zoom = minf(desired_zoom,zoom_limit*.78)
	elif focus_weight>0.0 and fall_weight<1.0:
		desired_zoom = lerpf(desired_zoom,zoom_limit,focus_weight)
	desired_zoom = minf(desired_zoom,zoom_limit)
	var response = 10.0 if match_model.phase=="ready" else (24.0 if focus_weight>0.0 else (5.0 if approach_slow else 4.0))
	var blend = 1.0-exp(-real_delta*response)
	camera.zoom = camera.zoom.lerp(Vector2.ONE*desired_zoom,blend)
	# Two falling bodies can expand the framing envelope faster than the
	# eased zoom-out. Constrain the current zoom as well as its target;
	# otherwise there is no camera position that can fit the new envelope.
	if fall_rect.has_area():camera.zoom=camera.zoom.min(Vector2.ONE*zoom_limit)
	var viewport_center_y = get_viewport_rect().size.y*.5
	var framing_y = (vertical_bounds.x+vertical_bounds.y)*.5-(safe.get_center().y-viewport_center_y)/maxf(.01,camera.zoom.y)
	camera.position = camera.position.lerp(Vector2(center_x,framing_y),blend)
	# Keep the entire envelope between the HUD bands during zoom transitions.
	var lowest_center = vertical_bounds.y-(safe.end.y-viewport_center_y)/camera.zoom.y
	var highest_center = vertical_bounds.x-(safe.position.y-viewport_center_y)/camera.zoom.y
	if lowest_center<=highest_center:
		camera.position.y = clampf(camera.position.y,lowest_center,highest_center)
	if fall_rect.has_area():
		var viewport_center_x=get_viewport_rect().size.x*.5
		var left=fall_rect.end.x-(safe.end.x-viewport_center_x)/camera.zoom.x
		var right=fall_rect.position.x-(safe.position.x-viewport_center_x)/camera.zoom.x
		if left<=right:camera.position.x=clampf(camera.position.x,left,right)
	if match_model.phase=="ready":
		# Interpolate the rider's SCREEN position, not two incompatible
		# world centres while zoom changes. The old blend briefly cropped
		# both horses during the ready-to-follow transition.
		var settle = 1.0-smoothstep(.25,1.35,float(match_model.phase_time))
		var player_screen_x = lerpf(720.0-Model.START_X*.28,270.0,settle)
		camera.position.x = 720+a+(720-player_screen_x)/camera.zoom.x
	# Both complete mounts fit horizontally before the upper panel retreats.
	# Hold the main ground line in the lower half until both are visible.
	var approaching := before_crossing and terminal_at<=0 and match_model.phase in ["ready","charge"]
	var split_amount := smoothstep(1100,1650,separation) if approaching else 0.0
	var screen := get_viewport_rect().size
	var drive133=run_pressure133(match_model.fighters[0])
	var enemy133=run_pressure133(match_model.fighters[1])
	if split_amount>0:
		var follow := smoothstep(1450,2350,separation)
		var fit_zoom := minf(RUNUP_ZOOM,(screen.x-210)/(separation+250))
		var split_zoom := lerpf(fit_zoom,RUNUP_ZOOM+.061*drive133,follow)
		var z := lerpf(camera.zoom.x,split_zoom,split_amount)
		var combined_x:float = world.position.x+(a+b)*.5
		# Walk out of the rear third into the frame on a real burst of pace.
		var lead_x:float = world.position.x+a+screen.x*(.22-.066*drive133)/z
		camera.zoom=Vector2.ONE*z
		camera.position.x=lerpf(camera.position.x,lerpf(combined_x,lead_x,follow),split_amount)
		var lower_center_y:float = world.position.y+float(match_model.fighters[0].lane_y)-screen.y*.33/z
		camera.position.y=lerpf(camera.position.y,lower_center_y,split_amount)
	camera.force_update_scroll()
	charge_split.frame(split_amount,screen,world.position+Vector2(b,float(match_model.fighters[1].lane_y)),RUNUP_ZOOM+.053*enemy133,get_canvas_transform(),backdrop,enemy133)

func _update_scenery115() -> void:
	# The painted ground starts at 59% of both existing backgrounds. A
	# camera closeup moved the far lane above that fixed screen-space edge,
	# making a physically grounded rider appear to hover against the stand.
	# Anchor the scenery to the projected lane floor, preserving its aspect
	# ratio and overscan. No rider, contact plane or shadow is repositioned.
	if not is_instance_valid(backdrop) or not is_instance_valid(world):return
	var viewport:Vector2=get_viewport_rect().size
	var far_floor_y:float=(world.get_global_transform_with_canvas()*Vector2(0,-20)).y
	var aspect:float=backdrop.texture.get_size().aspect() if backdrop.texture else 1600.0/900.0
	var height=maxf(900.0,maxf(viewport.y+90.0,(viewport.x+280.0)/aspect))
	var ground_line=minf(-45.0+height*.59,far_floor_y-28.0)
	height=maxf(height,(viewport.y+45.0-ground_line)/.41)
	var width=height*aspect
	backdrop.size=Vector2(width,height)
	var margin=maxf(0.0,(width-viewport.x)*.5-2.0)
	backdrop.position=Vector2((viewport.x-width)*.5-margin*clampf((camera.position.x-720.0)/2350.0,-1,1),ground_line-height*.59)

func _mounted_vertical_bounds() -> Vector2:
	var top = INF
	var bottom = -INF
	for fighter in match_model.fighters:
		var lane = float(fighter.get("lane_y",0.0))
		top = minf(top,world.position.y+lane-350.0)
		bottom = maxf(bottom,world.position.y+lane+26.0)
	return Vector2(top,bottom)

func _fall_camera_rect() -> Rect2:
	# Track the real detached body (including helmet, shield and both boots).
	# A growing envelope avoids zoom pumping as knees fold. Include both people
	# on a simultaneous KO; never favour one just because its event came first.
	var rect=Rect2()
	for body in effects.bodies:
		if is_instance_valid(body):
			var bounds: Rect2=body.world_body_rect()
			rect=rect.merge(bounds) if rect.has_area() else bounds
	if not rect.has_area(): return rect
	fall_frame_size=fall_frame_size.max(rect.size+Vector2(64,64))
	return Rect2(rect.get_center()-fall_frame_size*.5,fall_frame_size)

func _advance_occlusion117(real_delta: float) -> void:
	# A visual clock advances once per displayed frame, not once per physics
	# catch-up callback. Use wall time like the contact camera so bullet time
	# does not hide the fallen body behind an opaque horse for longer.
	if paused or real_delta<=0.0:return
	var far_fall = false
	for fallen in effects.bodies:
		if is_instance_valid(fallen) and float(fallen.fighter.get("lane_y",0))<0:
			far_fall = true
	# Retain the former normal-speed 60FPS terminal fade (three view updates
	# per render frame), with one explicit rate and no duplicate integration.
	var fade_blend = 1.0-exp(-24.0*minf(real_delta,.1))
	rail.modulate.a = lerpf(rail.modulate.a,.22 if far_fall else 1.0,fade_blend)
	for i in range(2):
		var fighter = match_model.fighters[i]
		var horse_alpha:=1.0
		for fallen in effects.bodies:
			if not is_instance_valid(fallen) or float(fighter.get("lane_y",0))<=float(fallen.fighter.get("lane_y",0)):continue
			# Use actual overlap instead of dimming an entire horse until its
			# centre is 360 px away. Once the body is drawn in front, the
			# surviving mount should still visibly support its rider.
			var separation:=absf(riders[i].position.x-fallen.position.x)
			var in_front:=smoothstep(.23,.36,float(fallen.age))
			var floor_alpha:=lerpf(.32,.72,in_front)
			horse_alpha=minf(horse_alpha,lerpf(floor_alpha,1.0,smoothstep(82.0,218.0,separation)))
		riders[i].horse_opacity = lerpf(riders[i].horse_opacity,horse_alpha,fade_blend)

func _update_views() -> void:
	for i in range(2):
		var fighter = match_model.fighters[i]
		var departing = 0.0
		if match_model.phase == "ended" and terminal_at > 0 and not bool(fighter.get("physics115",false)):
			departing = departure_elapsed*float(fighter.speed)*int(fighter.direction)
		riders[i].position = Vector2(float(fighter.x)+departing, float(fighter.get("lane_y",0.0)))
		# Results freeze the existing phase and departure position. Preserve
		# that pose on both the horse renderer and the model-driven saddle;
		# switching only the renderer to standing disconnected their geometry.
		riders[i].moving = match_model.phase=="charge" or (match_model.phase=="turn" and fighter.gait_moving) or (match_model.phase=="ended" and float(fighter.speed)>.5)
		# Approach the shield plane gradually on an intercepted line.
		# The scoring ray stays in the original lane throughout.
		var target=match_model.fighters[1-i]
		var close=absf(fighter.x-target.x)<830.0
		var guard_visible=target.shield>0.0 and not target.get("unseated",false)
		var shift=Rider.guard_offset148(target) if guard_visible and (i==0 or close) else Vector2.ZERO
		if i==0:combat_cues.shield_offset148=shift
		var rider=riders[i]
		rider.follow_guard148(target,shift)
		if not fighter.acted and not fighter.broken and not shift.is_zero_approx() and close:
			var line=Cues.project(match_model,i)
			if line.zone=="shield":
				rider.guard_target148=(shift+Rider.cue_delta155(target,line.entry))*(1.0-smoothstep(0.0,240.0,absf(line.tip.x-line.entry.x)))
		riders[i].visible = true
		riders[i].blood_enabled = GameState.profile.settings.blood
	effects.blood_enabled = GameState.profile.settings.blood
	for fallen in effects.bodies:
		if is_instance_valid(fallen):
			for renderer in [fallen.visual,fallen.far_leg]:
				# Views update on every physics tick, but their articulated pose
				# renders once per process frame. Queuing here flushed a full
				# redraw after EACH catch-up tick (18 drawings for two people in
				# one slow frame), amplifying a small fall cost into a stall.
				if renderer.blood_enabled != GameState.profile.settings.blood:
					renderer.blood_enabled = GameState.profile.settings.blood
					renderer.queue_redraw()
	zone_overlay.visible = training_zones and _show_detailed_combat113()
	combat_cues.enabled = GameState.profile.settings.get("aim_cues",true)

func _show_detailed_combat113() -> bool:
	return bool(GameState.profile.settings.get("detailed_combat",false))

func _update_hud() -> void:
	if not match_model or not callout:
		return
	var detailed = _show_detailed_combat113()
	hud.visible = not is_finished
	var phase = match_model.phase
	var f = match_model.fighters[0]
	var projection = Cues.project(match_model)
	var notice = _combat_notice()
	var show_aim = defence_line153<0 and bool(GameState.profile.settings.get("aim_cues",true))
	var aim_text = notice if not notice.is_empty() else (Cues.line_text(projection) if projection.active else _exchange_hint())
	aim_label.add_theme_color_override("font_color",UI.GOLD if not notice.is_empty() else Cues.COLORS[projection.zone])
	# Aim assistance is optional; weapon failure and an exhausted arm are
	# essential state feedback. They must not live only in hidden diagnostics.
	aim_label.get_parent().visible = show_aim or not notice.is_empty()
	hint.visible = (show_aim or practice_guide!=null) and not bool(f.get("ko",false)) and phase!="ended"
	speed_meter.value = float(f.speed)
	# HORSE-065: a tired horse can still be urged, but no longer holds the gallop.
	var pace_caption := "速度"
	if phase=="charge":
		var acceleration := float(f.get("acceleration",0.0))
		if acceleration>45:pace_caption="加速"
		elif acceleration< -45:pace_caption="减速"
		else:pace_caption=Rider.Gait.NAMES[Rider.Gait.gait_index(float(f.speed))]
	var tired = float(f.stamina)<Model.Condition.TIRED
	# Match the model's equipment/load-adjusted cruise target. A fast horse
	# cruising normally must not appear to brake forever in the HUD.
	var speed_multiplier = float(f.stats.get("speed",1.0))*Model.Condition.load_speed_factor(f.stats)
	var cruise_target = Model.TROT_SPEED*speed_multiplier
	var pace_text = ("马力不足" if tired else "催马冲刺") if f.boost else ("减速调枪" if float(f.speed)>cruise_target+20 else "松缰缓行")
	if phase=="ready":
		pace_text = "按住，准备催马" if f.boost else "整装待发"
	elif phase=="turn":
		pace_text = "回身让马歇口气"
	elif phase=="ended":
		pace_text = "交锋结束"
	var gait_name = Rider.Gait.NAMES[Rider.Gait.gait_index(float(f.speed))]
	# Urging is an input, not proof of speed: a tired horse can still be slow.
	# Keep the actual gait visible through acceleration AND release/coasting.
	speed_label.text = "%s · %s" % [gait_name,pace_text] if phase=="charge" else pace_text
	if detailed:
		speed_label.text = "%s · %s %d" % [pace_text,gait_name,roundi(float(f.speed))]
	var pace_color = smoothstep(Model.TROT_SPEED,Model.GALLOP_SPEED,float(f.speed)) if phase=="charge" else 0.0
	speed_label.add_theme_color_override("font_color",Color("c2d8ce").lerp(Color("f1bd67"),pace_color))
	var C = Model.Condition
	var stamina = float(f.stamina)
	stamina_bar.size = Vector2(468.0*clampf(stamina/100.0,0,1),10)
	stamina_bar.color = Color("6fae5a") if stamina>=C.TIRED+15 else (Color("d1a64a") if stamina>=C.TIRED else Color("c9573f"))
	if detailed:
		var rate = -C.urged_rate(f.stats,float(f.speed),Model.GALLOP_SPEED*speed_multiplier,cruise_target) if bool(f.boost) and phase=="charge" else (C.rest_rate(f.stats) if phase in ["ready","turn"] else C.recovery_rate(f.stats,float(f.speed),Model.GALLOP_SPEED*speed_multiplier,cruise_target))
		if phase=="ended" or stamina<=0.0 and rate<0.0 or stamina>=100.0 and rate>0.0:
			rate = 0.0 # Display the clamped change, not impossible gain/loss at a limit.
		var load_ratio = C.load_kg(f.stats)/maxf(1.0,C.capacity_kg(f.stats))
		fatigue_label.text = "马力 %d · 全速上限 %d%% · %+.1f/秒 · 负重 %d/%dkg (%d%%)" % [roundi(stamina),roundi(minf(C.gallop_ceiling(stamina),C.stride_ceiling(f.stride156))*100.0),rate,roundi(C.load_kg(f.stats)),roundi(C.capacity_kg(f.stats)),roundi(load_ratio*100.0)]
	else:
		var pace_tip = "马力"
		if phase=="charge":
			if stamina<1 and f.boost:pace_tip = "马力耗尽 · 松开恢复"
			elif not f.boost and stamina<99:pace_tip = "马力恢复 · 可再催马" if not tired and f.stride156>.35 else "马力恢复"
			elif tired:pace_tip = "马力不足 · 冲速下降"
			elif f.boost:pace_tip = "马力 · 步幅已展开" if f.stride156>=C.STRIDE_READY else "马力 · 步幅渐展"
		elif phase=="turn":pace_tip = "马力恢复"
		fatigue_label.text = pace_tip
	fatigue_label.add_theme_color_override("font_color",UI.INK if stamina>=C.TIRED else Color("f08a6a"))
	var guard_text = GUARD_NAMES[guard_slot]+" · "+["下身较易暴露","头腹较易暴露","头胸较易暴露"][guard_slot]
	if absf(float(f.guard)-GUARD_VALUES[guard_slot])>.08:
		guard_text = "正在换盾，留意空隙"
	if float(f.shield)<=0:
		guard_text = "盾碎了，侧身避枪"
	for i in range(guard_buttons.size()):
		guard_buttons[i].button_pressed = i==guard_slot
		guard_buttons[i].visible = not f.get("unseated",false)
		guard_buttons[i].disabled = float(f.shield)<=0 or is_finished or f.get("unseated",false)
	var tactics_text = "%s　|　枪稳 %d%%　|　平衡 %d%%　|　重心 %d%%　|　盾 %d%%　|　臂力 %d%%" % [guard_text,roundi(float(f.lance_stability)*100),roundi(f.balance),roundi((1.0-float(f.get("unsteady",0.0)))*100),roundi(float(f.shield)/float(f.stats.get("shield_capacity",78.0))*100),roundi(float(f.get("arm",100.0)))]
	if not detailed:
		tactics_text = guard_text
		if mode=="war" and float(f.get("head_load",0.0))>=Model.WAR_HEAD_LOAD_LIMIT*.5:
			tactics_text += "　· 头部重创，谨防再中"
		elif float(f.hp)<35: tactics_text += "　· 重伤"
		elif float(f.hp)<70: tactics_text += "　· 受伤"
		# FEEL-094: flailing is the one balance problem the player can fix now.
		if float(f.get("unsteady",0.0))>.45: tactics_text += "　· 重心不稳，减少急摆"
		elif int(f.get("seat_warning153",0))>0: tactics_text += "　· "+Status098.support_text153(f)
		elif not f.broken and float(f.lance_stability)<.65: tactics_text += "　· 枪未稳住"
	if f.broken:
		tactics_text += "　· 枪已断"
		if mode=="arena" and match_model.pass_number<match_model.max_passes167:
			tactics_text += "，下轮换新枪"
		elif mode=="war":
			tactics_text += "，仅余残柄"
	if float(f.get("arm",100.0))<40.0:
		tactics_text += "　· 手臂酸软"
	if approach_slow:
		tactics_text += "　· 接近放缓"
	if not detailed and bool(f.ko):
		# Once unhorsed, further defensive advice is no longer actionable.
		tactics_text = _terminal_notice113(f)
	tactics_label.modulate = Color(1.3,1.2,.7) if Time.get_ticks_msec()<input_flash_until else Color.WHITE
	if practice:
		hint.text = "练习 · 催马%s　调枪%s　防盾%s　俯仰%s" % ["✓" if learned.boost else "·","✓" if learned.aim else "·","✓" if learned.guard else "·","✓" if learned.posture else "·"]
	if practice_guide:
		var gap139 = float(match_model.fighters[1].x)-float(f.x) if phase=="charge" and not f.acted else -1.0
		tactics_text = practice_guide.instruction(bool(GameState.profile.settings.mouse_only),_practice_coach_waits122(),using_touch132,gap139,float(f.stamina))
		hint.text = "教练收枪 · 先专心练动作" if not practice_guide.coach_attacks() else "教练开始出枪 · 留意实际格挡回报"
		if _practice_coach_waits122(): hint.text="本轮教练收枪 · 下一轮开始练习格挡"
		if practice_guide.complete(): hint.text = ("专项完成" if practice_guide.first_step>0 else "八项完成")+" · 可查看小结或继续对冲"
		lesson_result_button.visible = practice_guide.complete() and not is_finished
	tactics_label.text=tactics_text
	var hud_now = pause_started if paused else Time.get_ticks_msec()
	if not detailed and contact_label.has_meta("diagnostic_notice113"):
		contact_label.text=""
		contact_label.remove_meta("diagnostic_notice113")
		if enemy_contact_label.text.is_empty():contact_until=0
	contact_label.visible = hud_now<contact_until and phase in ["charge","ended"]
	enemy_contact_label.visible = contact_label.visible
	contact_panel.visible = contact_label.visible
	for label in [contact_label,enemy_contact_label]:
		if label.has_meta("compact_hit") and bool(label.get_meta("display_debug"))!=detailed:
			label.text = str(label.get_meta("debug_hit" if detailed else "compact_hit"))
			label.set_meta("display_debug",detailed)
	pass_label.text = "PASS  %02d / %02d" % [match_model.pass_number,match_model.max_passes167]
	if match_model.mode=="arena":
		# EQUIP-067 tournament scoring: shown beside the pass count.
		pass_label.text = "%02d/%02d · 比分 %d : %d" % [match_model.pass_number,match_model.max_passes167,int(match_model.fighters[0].get("score",0)),int(match_model.fighters[1].get("score",0))]
	if phase == "ready":
		callout.text = "准备 · %d" % maxi(1,ceili(match_model.phase_time))
		callout.modulate.a = 1
		subcallout.text = "整装 · %d" % maxi(1,ceili(match_model.phase_time))
		intermission.text = "每轮换新枪" if mode=="arena" else ("骑枪已断 · 残柄作战" if match_model.fighters[0].broken else "实战 · 留意防护")
		if not practice and level.is_empty() and FreeDuel120.difficulty(GameState.profile)==0:
			intermission.text="入门 · 前两轮对手只防守，末轮瞄胸出枪"
	elif phase == "charge":
		callout.text = ""
		var gap = float(match_model.fighters[1].x)-float(f.x)
		subcallout.text = "对手在前方 · 按住催马，松手减速" if gap>2000 else ""
		if practice_guide and not practice_guide.complete():
			subcallout.text = "教练收枪 · 先按上方提示练动作" if not practice_guide.coach_attacks() else "教练瞄准胸口 · 提前把盾移到护胸"
			if _practice_coach_waits122(): subcallout.text="下一轮教练瞄胸 · 提前护胸并前倾支撑"
		elif not practice and level.is_empty() and FreeDuel120.difficulty(GameState.profile)==0 and gap>1200:
			subcallout.text="对手收枪防守 · 练习瞄准露出的胸腹" if match_model.pass_number<3 else "末轮来枪 · 提前护胸，稳住身体"
	elif phase == "turn":
		callout.text = "回身重整"
		subcallout.text = "下一次对冲即将开始"
		intermission.text = "调整枪盾 · 马匹恢复体力"
	elif phase == "ended":
		callout.text = "交锋已定"
		subcallout.text = ""
	callout.visible = not is_finished and phase in ["ready","turn","ended"] and not contact_panel.visible
	# DEV-113: detailed values require an explicit setting; H only toggles geometry within that mode.
	status_gauges.visible = not detailed and not is_finished
	if status_gauges.visible:
		status_gauges.minimal113=true
		status_gauges.contact_active113=contact_label.visible
		status_gauges.pass_limit167 = match_model.max_passes167
		status_gauges.refresh(match_model.fighters,exchange_log,match_model.pass_number)
	debug_numbers.visible = detailed and not is_finished
	if debug_numbers.visible:
		var enemy = match_model.fighters[1]
		debug_numbers.text = "你 HP %d 平衡 %d  |  对手 HP %d 平衡 %d %s  |  %s\n伤情 %d%% · 意识 %d · 鞍座支撑 %d%% · 滑移 %.1f · 枪臂 %d · 盾臂 %d · 枪稳 %d%% · 盾 %d%%  |  %s" % [roundi(f.hp),roundi(f.balance),roundi(enemy.hp),roundi(enemy.balance),Status098._guard_readout(enemy),fatigue_label.text,roundi(float(f.get("injury",0))*100),roundi(float(f.get("consciousness",100))),roundi(float(f.get("seat_support",1))*100),float(f.get("seat_offset",0)),roundi(float(f.get("arm",100))),roundi(float(f.get("guard_arm",100))),roundi(float(f.lance_stability)*100),roundi(float(f.shield)/maxf(1,float(f.stats.get("shield_capacity",150)))*100),guard_text]
	tactics_label.visible = false
	speed_label.visible = detailed
	# Diagnostic pace shares the lower-right horse gauge.
	speed_label.position = Vector2(950,1)
	fatigue_label.visible = not detailed
	pass_label.visible = detailed
	subcallout.visible = false
	intermission.visible = false
	callout.position = Vector2(603,116)
	callout.size = Vector2(234,36)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not detailed:
		contact_label.position = Vector2(24,1)
		contact_label.size = Vector2(350,24)
		enemy_contact_label.position = Vector2(1066,1)
		enemy_contact_label.size = Vector2(350,24)
		for label in [contact_label,enemy_contact_label]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if UI.Lingo.english:
				# English reports are wider and ran over the health loss beside them.
				label.position.x += 80
				label.size.x = 270
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				if label.text!=str(label.get_meta("fitted164","")):
					label.set_meta("fitted164",label.text)
					var shown = 17
					var said = UI.Lingo.say(label.text)
					while shown>12 and label.get_theme_font("font").get_string_size(said,HORIZONTAL_ALIGNMENT_LEFT,-1,shown).x>268: shown -= 1
					label.add_theme_font_size_override("font_size",shown)
		if not practice_guide:
			hint.visible=false
			aim_text=notice.get_slice(" · ",0) if not notice.is_empty() else (Cues.line_text(projection) if show_aim and projection.active else "")
			if notice.is_empty() and not practice and level.is_empty() and FreeDuel120.difficulty(GameState.profile)<=1:
				var beginner_gap=absf(float(match_model.fighters[1].x)-float(f.x))
				if phase=="ready" or (phase=="charge" and beginner_gap>1200):
					var free_tier=FreeDuel120.difficulty(GameState.profile)
					var attacks=match_model.pass_number in FreeDuel120.PROFILES[free_tier].attack_passes
					if not attacks:aim_text="对手收枪护头 · 试攻露出的胸腹"
					else:aim_text="末轮对手瞄胸 · 提前护胸稳住身体" if free_tier==0 else "对手开始出枪 · 看枪尖高度提前移盾"
			# RIVAL-160: say what he remembers while there is still time to adapt.
			# LEVEL-167: the house rule first, his memory once the horses are off.
			if notice.is_empty() and (level.has("rival160") or level.has("rules167")) and match_model.pass_number==1:
				var gap160=float(match_model.fighters[1].x)-float(f.x)
				var told167 = Rules167.notice(level.rules167) if level.has("rules167") else ""
				if level.has("rival160") and not str(level.rival160.callout).is_empty() and (phase!="ready" or told167.is_empty()): told167 = str(level.rival160.callout)
				if phase=="ready" or (phase=="charge" and gap160>2600.0):aim_text=told167
			if notice.begins_with("鞍座失稳"):aim_text="失稳 · 回正身体"
			aim_label.get_parent().visible=not aim_text.is_empty()
		# If the notice is absent, the weapon gauges remain readable without
		# filling the empty centre with repeated control instructions.
		hud_guard_help113.visible=practice_guide!=null or phase in ["ready","turn"]
		hud_speed_caption113.text=pace_caption
	else:
		contact_label.position = Vector2(18,0)
		contact_label.size = Vector2(690,30)
		enemy_contact_label.position = Vector2(735,0)
		enemy_contact_label.size = Vector2(685,30)
		for label in [contact_label,enemy_contact_label]: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hud_guard_help113.visible=true
		hud_speed_caption113.text=pace_caption
	# Lesson instructions are essential in either HUD mode. Turning off aim
	# assistance must not hide the course inside its shared aim-panel parent.
	# The hint itself still follows the KO/ended visibility gate above.
	if practice_guide:
		hint.text=tactics_text
		aim_label.get_parent().visible=true
	if using_touch132:
		hud_guard_help113.visible=false
		if not practice_guide and not detailed and notice.is_empty() and phase=="ready":
			aim_text="左按催马，右滑收速　·　右侧上下调枪"
			aim_label.get_parent().visible=true
	if defence_line153>=0 and not f.ko and phase!="ended":
		aim_label.get_parent().visible=true
		aim_text="自动催马 · 调整盾位，接枪前稳住重心"
		if not notice.is_empty():aim_text=notice
		hint.visible=true
		hint.text="左侧上下滑动倾身，轻触底栏换盾" if using_touch132 else ("滚轮向下后仰 · 按中键回正 · 向上前倾" if GameState.profile.settings.mouse_only else "W 前倾　S 后仰　松开回正 · 提前架盾")
	if defence_line153>=0 and not exchange_log.is_empty() and not f.ko:
		var first:Dictionary=exchange_log[0]
		if first.get("zone","")=="shield":
			aim_text="盾牌破裂 · 观察骑手能否坐稳" if first.get("shield_broke",false) else "来枪已挡住 · 留意鞍座支撑"
		else:
			aim_text="来枪越过盾牌 · "+Cues.contact_name(first)
		hint.visible=false
	if f.get("unseated",false):
		hud_guard_help113.visible=false
		hint.visible=false
		aim_text=_terminal_notice113(f)
		aim_label.get_parent().visible=true
	aim_label.text=aim_text
	hud_brand113.visible=detailed
	hud_context113.position.x=290 if detailed else 24
	# Two CJK text lines are taller than the original one-line 40px band.
	# Fit the existing 58..144px HUD area without covering the riders.
	hud_status_strip113.size.y=maxf(40.0,ceilf(debug_numbers.get_minimum_size().y)+4.0) if detailed else 40.0
	contact_panel.position.y=58.0+hud_status_strip113.size.y if detailed else 98.0
	contact_panel.size.y=144.0-contact_panel.position.y if detailed else 46.0
	hud_status_strip113.self_modulate.a=1.0 if detailed else 0.0
	contact_panel.self_modulate.a=1.0 if detailed else 0.0
	# Keep the short countdown legible over bright sky without restoring a
	# full-width explanatory band. Both HUD modes retain this essential cue.
	ready_panel.position=callout.position
	ready_panel.size=callout.size
	ready_panel.visible=callout.visible
	runup_panel.visible=false
	if not paused and Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _terminal_notice113(fighter: Dictionary) -> String:
	# Both HUD rows describe the current physical state. Consciousness loss
	# is not health exhaustion, and war does not use tournament retirement.
	if bool(fighter.get("dead",false)): return "骑手阵亡"
	if bool(fighter.get("unseated",true)): return "落马出局"
	return "骑手昏厥" if bool(fighter.get("unconscious",false)) else "无法继续"

func _combat_notice() -> String:
	var player: Dictionary = match_model.fighters[0]
	if bool(player.get("ko",false)):
		return _terminal_notice113(player)
	# ROUTE-164: name the card that just changed this exchange, or the ones
	# already earned while there is time to use them.
	if player.has("knack164") and Time.get_ticks_msec()<knack_until164: return knack_told164
	if match_model.phase=="ended": return ""
	if float(player.get("seat_support",1.0))<.35: return "鞍座失稳 · 回正身体"
	if player.has("knack164") and (match_model.phase=="ready" or (match_model.phase=="charge" and float(match_model.fighters[1].x)-float(player.x)>3400.0)):
		var armed164 = Journey164.armed_text(player,match_model.pass_number)
		if not armed164.is_empty(): return armed164
	if float(player.get("shield",1.0))<=0.0: return "盾已破 · 用俯仰避开来枪"
	if mode=="war" and float(player.get("head_load",0.0))>=Model.WAR_HEAD_LOAD_LIMIT*.5:
		return "头部重创 · 提前护头"
	if bool(player.get("broken",false)):
		if mode=="war": return "枪已断 · 残柄射程与冲力下降"
		return "枪已断 · 下轮换新枪" if match_model.pass_number<match_model.max_passes167 else "枪已断 · 先护住身体"
	if float(player.get("unsteady",0.0))>.45: return "重心不稳 · 减少急摆"
	if float(player.get("rear_motion153",0.0))>.32: return "重心后移 · 收住后仰"
	if int(player.get("seat_warning153",0))>0: return "鞍座承压 · 稳住身体"
	if float(player.get("guard_arm",100.0))<40.0: return "移盾变慢 · 保持盾位恢复"
	if float(player.get("arm",100.0))<40.0: return "枪臂疲劳 · 放缓调枪"
	return ""

func _exchange_hint() -> String:
	if match_model.phase=="ended":
		return "对冲结束"
	if match_model.phase=="ready":
		return "准备好，提前举盾"
	if match_model.phase=="turn":
		return "准备下一轮"
	var player: Dictionary = match_model.fighters[0]
	var opponent: Dictionary = match_model.fighters[1]
	if float(player.x)>=float(opponent.x):
		return "准备回身"
	if bool(player.acted):
		return "稳住身体" if bool(opponent.acted) else "举盾防住来枪"
	return "提前举盾，盯住枪尖"

func _draw() -> void:
	if not presentation_ready: return
	if preload("res://scripts/core/window_activity.gd").suspended():
		return
	for i in range(2):
		if match_model:
			var point = world.position+riders[i].position+Vector2(0,12)
			var air = clampf(-float(Model.gait_pose(match_model.fighters[i]).offset.y)/30.0,0,1)
			draw_set_transform(point,0,Vector2(lerpf(1,.91,air),lerpf(.22,.17,air)))
			draw_circle(Vector2.ZERO,125,Color(0,0,0,lerpf(.19,.13,air)))
			draw_set_transform(Vector2.ZERO)
	# A fallen rider needs the same ground reference as a mount. This lives
	# behind the actors/rail, on his actual lane floor, and never alters the
	# support solver. A high airborne body casts a lighter, softer footprint;
	# contact gathers it under the supported silhouette rather than the hip.
	if effects:
		for fallen in effects.bodies:
			if not is_instance_valid(fallen):continue
			var bounds: Rect2 = fallen.world_body_rect()
			var floor_point = fallen.get_parent().to_global(Vector2(0,fallen.ground_y))
			var center = to_local(Vector2(bounds.get_center().x,floor_point.y))
			var height = maxf(0.0,float(fallen.ground_y)-fallen.position.y-fallen.lowest_body_point())
			var airborne = smoothstep(0.0,160.0,height)
			var radius = clampf(bounds.size.x*.44,24.0,126.0)
			draw_set_transform(center,0,Vector2(1.0,lerpf(7.0,12.0,airborne)/radius))
			draw_circle(Vector2.ZERO,radius,Color(.10,.08,.05,lerpf(.23,.055,airborne)))
			if height<20.0:
				draw_set_transform(center,0,Vector2(.80,3.0/radius))
				draw_circle(Vector2.ZERO,radius,Color(.08,.06,.04,.11*(1.0-smoothstep(0.0,20.0,height))))
			draw_set_transform(Vector2.ZERO)

func _draw_rail() -> void:
	# A separate canvas item sits between the far and near mounts, rather
	# than the parent's draw call (which is behind every child).
	for x in range(-5700,5800,130):
		rail.draw_rect(Rect2(x,-92,12,104),Color("58432c"))
		rail.draw_rect(Rect2(x+2,-92,3,104),Color("a0814e"))
		# Individual coloured course marks break up the repeating fence:
		# their passage gives both lanes the same distance reference.
		if posmod(x+5700,520)==0:
			rail.draw_rect(Rect2(x-2,-85,16,29),Color("583421"))
			rail.draw_rect(Rect2(x,-85,12,24),Color("a63420"))
			rail.draw_rect(Rect2(x,-81,12,6),Color("f6ce70"))
			rail.draw_rect(Rect2(x+2,-70,5,5),Color("efb24b"))
	rail.draw_rect(Rect2(-5700,-94,11500,12),Color("9e7843"))
	rail.draw_line(Vector2(-5700,-94),Vector2(5800,-94),Color("d3af69"),2)
	rail.draw_rect(Rect2(-5700,-43,11500,7),Color("705231"))

func _draw_track() -> void:
	# World-space hoof tracks and tufts supply a stable parallax reference.
	# Both lanes stay distinct and every mark remains fixed to the ground.
	for lane in [-32.0,32.0]:
		track.draw_rect(Rect2(-5700,lane+7,11500,28),Color(.36,.31,.22,.30))
		var dark_marks := PackedVector2Array()
		var light_marks := PackedVector2Array()
		for i in range(-74,75):
			var x = i*78.0
			var y = lane+16+posmod(i*17,15)
			dark_marks.append(Vector2(x,y))
			dark_marks.append(Vector2(x+19+posmod(i*7,21),y))
			light_marks.append(Vector2(x+35,y+7))
			light_marks.append(Vector2(x+43,y+7))
		track.draw_multiline(dark_marks,Color(.30,.26,.18,.46),3)
		track.draw_multiline(light_marks,Color(.65,.56,.36,.40),2)
	for i in range(-50,51):
		var x = i*113.0
		track.draw_polyline(PackedVector2Array([Vector2(x,83),Vector2(x-4,76),Vector2(x+1,80),Vector2(x+4,73)]),Color("777445"),2)

func _unhandled_input(event: InputEvent) -> void:
	if not presentation_ready:
		if event is InputEventKey and event.pressed and not event.echo and KEY_ESCAPE in [event.keycode,event.physical_keycode]:
			preparation_pause_requested = true
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keys = [event.keycode,event.physical_keycode]
		if is_finished:
			# The result belongs to Main. Escape leaves it, R restarts once,
			# and H reaches Main's report instead of toggling hidden hit zones.
			if KEY_ESCAPE in keys:
				get_viewport().set_input_as_handled()
				exit_requested.emit()
			elif KEY_R in keys:
				get_viewport().set_input_as_handled()
				replay_requested.emit()
			return
		if KEY_ESCAPE in keys:
			_toggle_pause()
			get_viewport().set_input_as_handled()
		elif KEY_R in keys:
			get_viewport().set_input_as_handled()
			replay_requested.emit()
			return
		elif KEY_H in keys and _show_detailed_combat113():
			training_zones = not training_zones
			zone_overlay.visible = training_zones
			enemy_contact_label.text = ""
			for label in [contact_label,enemy_contact_label]:
				for meta in ["compact_hit","debug_hit","display_debug"]:
					if label.has_meta(meta):label.remove_meta(meta)
			contact_label.set_meta("diagnostic_notice113",true)
			contact_label.add_theme_color_override("font_color",UI.GOLD)
			contact_label.text = "判定显示：金色盾牌 · 青色头 / 胸 / 腰腹" if training_zones else "判定显示已关闭"
			contact_until = Time.get_ticks_msec()+2300
		elif KEY_Q in keys and not paused:
			_select_guard((guard_slot+1)%3)
		elif KEY_1 in keys and not paused:
			_select_guard(0)
		elif KEY_2 in keys and not paused:
			_select_guard(1)
		elif KEY_3 in keys and not paused:
			_select_guard(2)
	if paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			wheel_lean = clampf(wheel_lean + .33,-1,1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			wheel_lean = clampf(wheel_lean - .33,-1,1)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			wheel_lean = 0
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_handle_touch132(event)

func _boost_requested132() -> bool:
	# Godot may mirror the aiming finger as left mouse button.
	var mouse_boost: bool = not ui_pointer_held and (mouse_held or (not using_touch132 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)))
	return mouse_boost or Input.is_physical_key_pressed(KEY_SPACE) or touch132.boosting()

func _touch_layout132(active: bool) -> void:
	if active==using_touch132: return
	using_touch132=active
	last_mouse_aim127=Vector2.INF
	for button in guard_buttons:
		button.position.y=6 if active else 32
		button.size.y=78 if active else 44
	hud_guard_help113.visible=not active

func _handle_touch132(event: InputEvent) -> bool:
	if paused or is_finished: return false
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if not touch_roles.has(event.index): return false
			touch132.release(event.index)
			return true
		_touch_layout132(true)
		var slot = _guard_at(event.position)
		if slot>=0:
			_select_guard(slot)
			return true
		if _pointer_over_hud(event.position): return false
		if touch132.press(event.index,event.position,720.0) and touch132.boosting():
			input_flash_until=Time.get_ticks_msec()+350
		return true
	if event is InputEventScreenDrag and touch_roles.has(event.index):
		var dy: float = touch132.drag(event.index,event.position)
		if not is_zero_approx(dy):
			var fighter: Dictionary=match_model.fighters[0]
			var hand_y:=Model.hand_position(fighter).y
			var reach:=Model.lance_input_length122(fighter)
			var bounds:=Model.aim_height_limits123(fighter)*reach+Vector2.ONE*hand_y
			var base:float=pointer_height120 if pointer_height_valid120 else hand_y+sin(pointer_aim)*reach
			# Relative travel means a new finger or a camera merge never snaps
			# the tip. Clamp before moving, so reversing works at either stop.
			_target_height132(clampf(clampf(base,bounds.x,bounds.y)+dy,bounds.x,bounds.y))
		return true
	return false

func _input(event: InputEvent) -> void:
	if not presentation_ready or is_finished: return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# Keep ownership through the HUD, including cancel and release.
		if _handle_touch132(event): get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			return
		if touch_roles.is_empty() and not paused:
			_touch_layout132(false)
		aim_pointer = event.position
	if event is InputEventMouseMotion and not paused and not _pointer_over_hud(event.position):
		_set_pointer_aim(event.position,true)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		ui_pointer_held = event.pressed and _pointer_over_hud(event.position)
		mouse_held = event.pressed and not paused and not ui_pointer_held
		if mouse_held:
			input_flash_until = Time.get_ticks_msec()+350
			learned.boost = true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and not paused:
		_select_guard((guard_slot+1)%3)

func _select_guard(slot: int) -> void:
	if paused or is_finished or (match_model and float(match_model.fighters[0].shield)<=0):
		return
	guard_slot = clampi(slot,0,2)
	guard_high = guard_slot==0
	learned.guard = true
	input_flash_until = Time.get_ticks_msec()+220
	if sound:
		sound.play("click",-16,.7)

func _guard_at(point: Vector2) -> int:
	for i in range(guard_buttons.size()):
		if is_instance_valid(guard_buttons[i]) and guard_buttons[i].get_global_rect().has_point(point):
			return i
	return -1

func _set_pointer_aim(point: Vector2, from_mouse: bool=false) -> void:
	if not match_model or not world:
		return
	var mouse = get_canvas_transform().affine_inverse()*point-world.position
	var upper := charge_split!=null and charge_split.contains_point(point) and charge_split.picture.modulate.a>=.5
	if upper:
		mouse=charge_split.unproject(point)-world.position
	if from_mouse and last_mouse_aim127.is_finite() and pointer_height_valid120:
		# Two camera origins can be hundreds of world units apart at the seam.
		# Limit a mouse motion to its own world-space travel, also during zoom.
		var fighter:Dictionary=match_model.fighters[0]
		var hand_y:=Model.hand_position(fighter).y
		var bounds:=Model.aim_height_limits123(fighter)*Model.lance_input_length122(fighter)+Vector2.ONE*hand_y
		var old:=clampf(pointer_height120,bounds.x,bounds.y)
		var scale_y:=charge_split.world_to_panel.get_scale().y if upper else get_canvas_transform().get_scale().y
		var dy:float=(point.y-last_mouse_aim127.y)/maxf(.01,scale_y)
		var candidate:=clampf(mouse.y,bounds.x,bounds.y)
		if candidate<minf(old,old+dy)-.01 or candidate>maxf(old,old+dy)+.01:
			mouse.y=clampf(old+dy,bounds.x,bounds.y)
		else:
			mouse.y=candidate
	last_mouse_aim127=point if from_mouse else Vector2.INF
	_target_height132(mouse.y)

func _target_height132(height: float) -> void:
	var previous = pointer_aim
	# In a fixed lane duel the readable choice is tip HEIGHT, not how far
	# horizontally the cursor happens to be from the approaching rider.
	pointer_aim = Model.aim_for_height122(match_model.fighters[0],height)
	pointer_height120=height
	pointer_height_valid120=true
	if absf(pointer_aim-previous)>.025:
		learned.aim = true
		aim_revision += 1

func _toggle_pause() -> void:
	if not presentation_ready:
		# Minimize/focus loss can arrive between construction slices. Remember
		# explicit Resume without touching HUD/audio nodes that do not exist yet.
		preparation_pause_requested = true
		if wind: wind.stream_paused = true
		if sound: sound.set_paused(true)
		return
	if is_finished:
		return
	paused = not paused
	if paused and is_instance_valid(fall_badge137):fall_badge137.hide()
	get_tree().paused = paused
	wind.stream_paused = paused
	sound.set_paused(paused)
	exchange_director.set_paused(paused)
	if paused:
		pause_started = Time.get_ticks_msec()
		_clear_touch()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_panel = UI.panel(hud,Rect2(465,160,510,480),Color(.055,.09,.07,.98))
		UI.label(pause_panel,"暂停",Vector2(28,24),24,UI.GOLD)
		var blood_switch = UI.check(pause_panel,"显示血腥表现",GameState.profile.settings.blood,Vector2(28,90),func(value):
			_pause_setting("blood",value)
			if not value:
				effects.clear_blood()
			_update_views())
		var shake_switch = UI.check(pause_panel,"镜头震动",GameState.profile.settings.shake,Vector2(28,140),func(value):_pause_setting("shake",value))
		var detail_switch = UI.check(pause_panel,"详细战斗信息",_show_detailed_combat113(),Vector2(28,190),func(value):
			_pause_setting("detailed_combat",value)
			if not value:training_zones=false
			_update_hud();_update_views())
		detail_switch.name="DetailedCombatPause"
		pause_save_notice = UI.label(pause_panel,"",Vector2(28,238),14,Color("efb566"),454)
		if staked161 and stake_live161() and match_model.phase!="ended": pause_save_notice.text = "本场押了赌注。重开或离场都算认输。"
		var resume_button = UI.button(pause_panel,"继续对冲",Rect2(28,270,454,52),_toggle_pause,true)
		var restart_button = UI.button(pause_panel,"重新比赛",Rect2(28,335,220,48),func():replay_requested.emit())
		if level.get("expedition",false):
			restart_button.disabled = true
			restart_button.text = "远征不可重开"
		var exit_button = UI.button(pause_panel,"返回试配" if not trial_stats143.is_empty() else "返回营地",Rect2(262,335,220,48),func():exit_requested.emit())
		UI.label(pause_panel,"关闭详细信息可恢复简洁界面。\n血腥设置只改变画面，不改变伤害或死亡结果。",Vector2(28,412),15,UI.MUTED,454)
		UI.focus_actions([blood_switch,shake_switch,detail_switch,resume_button,restart_button,exit_button],3)
	else:
		pause_panel.hide()
		pause_panel.queue_free()
		# Space belongs to urging the horse again, not activating a previously
		# focused Pause button when the player releases it after resuming.
		var focused = get_viewport().gui_get_focus_owner()
		if is_instance_valid(focused): focused.release_focus()
		var pause_duration = Time.get_ticks_msec()-pause_started
		if terminal_at > 0:
			terminal_at += pause_duration
		if contact_until>pause_started:
			contact_until += pause_duration
		# A paused impact resumes its remaining budget; paused wall time is
		# excluded from presentation just as it is from physics and audio.
		last_visual_time = Time.get_ticks_msec()
		Engine.time_scale = float(exchange_state.scale)

func _pause_setting(key: String, value: Variant) -> void:
	GameState.set_setting(key,value)
	if is_instance_valid(pause_save_notice):
		pause_save_notice.text = "" if GameState.save_error.is_empty() else "设置已应用，暂未保存；回营地可重试保存。"
		pause_save_notice.tooltip_text = GameState.save_error

func _clear_touch() -> void:
	spur_left = 0
	mouse_held = false
	ui_pointer_held = false
	touch132.clear()
	last_mouse_aim127=Vector2.INF

func _on_focus_lost() -> void:
	if not is_inside_tree():
		return
	_clear_touch()
	if not autoplay and not paused and not is_finished:
		_toggle_pause()

func _exit_tree() -> void:
	if wind:
		wind.stop()
		wind.stream = null
	if sound:
		sound.stop_all()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
