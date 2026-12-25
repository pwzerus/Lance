class_name RiderView
extends Node2D
const Trace099 = preload("res://scripts/core/frame_trace099.gd")
signal hoof_contact(leg_index: int)
signal armor_motion(strength: float)

const ATLAS = preload("res://assets/art/pixel_v03/rider_atlas.png")
# Alpha>=16/255 convex outline of the unchanged boot crop. Using atlas
# points keeps the floor envelope aligned with the anisotropically skinned
# boot, including its long toe; no per-frame image reads or new textures.
const BOOT_OUTLINE113 = [Vector2(744,736),Vector2(868,736),Vector2(873,900),Vector2(873,926),Vector2(872,928),Vector2(870,930),Vector2(798,930),Vector2(761,918),Vector2(749,912),Vector2(744,813)]
static var boot_vertices115=PackedVector2Array()
static var boot_weights126=PackedFloat32Array()
static var boot_uv115=PackedVector2Array()
static var boot_indices115=PackedInt32Array()
const WindowActivity = preload("res://scripts/core/window_activity.gd")
const Rig115 = preload("res://scripts/core/rider_rig115.gd")
const Model = preload("res://scripts/core/joust_match.gd")
const Art = preload("res://scripts/visual/equipment_art.gd")
const HorseArt = preload("res://scripts/visual/horse_art.gd")
const Gait = preload("res://scripts/visual/horse_gait.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")
const ShieldArt = preload("res://scripts/visual/shield_art.gd")
const Shield = preload("res://scripts/core/shield_geometry.gd")
const ContactCues = preload("res://scripts/visual/combat_cues.gd")
const Common = preload("res://scripts/visual/common_gear139.gd")
var cloth_id139 := ""
var cloth_colors139: Array = []
const ArmArt = preload("res://scripts/visual/rider_arm_art.gd")
const Face = preload("res://scripts/visual/character_face.gd")
const HeadFit = preload("res://scripts/visual/head_fit.gd")
const HorseSkin = preload("res://scripts/visual/horse_skin.gd")
const Lance = preload("res://scripts/visual/lance_art.gd")
const PIXEL_SHADER = preload("res://scripts/visual/mounted_pixel.gdshader")
const ARM_UPPER = 44.0
const ARM_LOWER = 46.0
const LANCE_SHOULDER = Vector2(-25,-64)
const SHIELD_SHOULDER = Vector2(25,-64)
const SHIELD_UPPER = ARM_UPPER
const SHIELD_LOWER = ARM_LOWER
const PARTS = {
	"horse_body":Rect2(14,364,407,259),"horse_head":Rect2(424,324,309,300),
	"horse_upper":Rect2(776,344,146,274),"horse_lower":Rect2(1067,357,125,252),
	"rider_leg":Rect2(687,633,204,288),"banner":Rect2(947,700,285,192),
	"coronel":Rect2(630,994,287,169),"point":Rect2(935,1048,298,87)}
var detached_lance_visible = true
var lance_only = false
var stock_depth148=Lance.BUTT145
var release_clock148=0.0
var detached_pose: Dictionary = {}
var detached_legs: Dictionary = {}
var detached_far_only = false
var detached_far_visible = true
var stirrup_alpha = 1.0
var arm_support145 = 1.0
# Fall age and the last drawn free arm, for a finite limb speed.
const ARM_SPEED163 = 900.0
var arm_clock163 = -1.0
# 0 when the lance has just broken, 1 once the fist follows the stub.
var snap163 = 1.0
var arm_trail163: Dictionary = {}
# Presentation-space correction for the OTHER rider's shield. Never used
# for aiming, damage or collision. Keep it through the hit stop.
var tip_offset148=Vector2.ZERO
var guard_target148=Vector2.ZERO
var guard_age148=INF
var guard_reach149=1.0
var slip148=0.0
var guard_local148=Vector2.ZERO
var strike_age148=INF
var strike_vector148=Vector2.ZERO
var strike_roll148=0.0
var free_swing146 = 0.0
var hand_open145 = 0.0
var horse_opacity = 1.0
var fighter: Dictionary = {}
var red = false
var clock = 0.0
var moving = false
var blood_enabled = false
var mode = "arena"
var impact_recoil = 0.0
var lance_recoil = 0.0
var shield_recoil = 0.0
var impact_velocity = 0.0
var lance_velocity = 0.0
var shield_velocity = 0.0
var contact_mark: Dictionary = {}
var stride_phase = 0.0
var preview = false
var last_cycles = [0.0,0.0,0.0,0.0]
var early_release = [false,false,false,false]
var release_cycles = [0.0,0.0,0.0,0.0]
var previous_contacts = [false,false,false,false]
var torso_texture: Texture2D
var head_texture: Texture2D
var shield_texture: Texture2D
var torso_has_authored_detail = false
var art_key = ""
var planted_feet: Array[float] = [INF,INF,INF,INF]
var leg_poses: Array[Dictionary] = []
var swing_starts: Array[Vector2] = [Vector2.INF,Vector2.INF,Vector2.INF,Vector2.INF]
var swing_durations: Array[float] = [.3,.3,.3,.3]
var last_feet: Array[Vector2] = [Vector2.INF,Vector2.INF,Vector2.INF,Vector2.INF]
var previous_stride_phase = 0.0
var cycles_initialized = false
var horse_skin: RefCounted
var horse_coat_key = ""
var far_hind_skin: RefCounted
var far_fore_skin: RefCounted
var visual_pose: Dictionary = {}
var armor_previous_height = INF
var armor_previous_velocity = 0.0
var armor_compression_peak = 0.0
var armor_cooldown = 0.0

func _init() -> void:
	var pixel_material = ShaderMaterial.new()
	pixel_material.shader = PIXEL_SHADER
	material = pixel_material

func _process(delta: float) -> void:
	var trace_started = Trace099.begin()
	_process_measured106(delta)
	Trace099.measure("rider_pose",trace_started)

func _process_measured106(delta: float) -> void:
	if WindowActivity.suspended():
		return
	clock += maxf(0.0,delta)
	if strike_age148<.32:
		strike_age148+=delta
	if guard_age148<.56:
		guard_age148+=delta
	# During the initial compression follow the deflecting face. As the
	# riders pass, sweep the point clear instead of stabbing twice.
	if guard_age148>0.0 and tip_offset148!=guard_target148:
		var speed=1850.0 if guard_age148<.56 else 960.0
		tip_offset148=tip_offset148.move_toward(guard_target148,delta*speed)
	if not contact_mark.is_empty():
		contact_mark.age += maxf(0.0,delta)
		if contact_mark.age>.62:
			contact_mark.clear()
	if not detached_pose.is_empty() or lance_only:
		_advance_recoil(delta)
		queue_redraw()
		return
	var speed = float(fighter.get("speed",0.0))
	if fighter.has("gait_phase") and not preview:
		stride_phase = float(fighter.gait_phase)
	else:
		stride_phase += delta*TAU*Gait.frequency(speed) if moving else delta*1.2
		if preview:
			fighter.gait_phase = stride_phase
			fighter.gait_moving = moving
	leg_poses.clear()
	var landed: Array[int] = []
	var phase_step = (stride_phase-previous_stride_phase)/TAU
	var reset_cycles = not moving or phase_step<0 or phase_step>=.5
	var stability = float(fighter.get("stats",{}).get("stability",1.0))
	var drive = float(fighter.get("motion_drive",0.0))
	if horse_skin!=null:horse_skin.advance_cloth(delta,speed if moving else 0.0,drive if moving else 0.0,stride_phase)
	var inertia = Model.seat_inertia(fighter)
	# ANIM-091: legs and skin share one presentation pose (rule pose + saddle-
	# pivoted rock/squat/sit, neck, head and tail), so hooves stay on the body.
	var leg_body = Gait.visual(Gait.body(stride_phase,speed,moving,stability,drive,Condition.fatigue(float(fighter.get("stamina",100.0))),inertia),stride_phase,speed,moving,drive,inertia,clock,float(fighter.get("unsteady",0.0)),float(fighter.get("reaction_horse",0.0)))
	visual_pose = leg_body
	var facing = int(fighter.get("direction",1))
	var blend = Gait.weights(speed)
	var cadence = maxf(.1,Gait.frequency(speed))
	for index in range(4):
		var cycle = Gait.leg_cycle(index,stride_phase,blend)
		if cycles_initialized and moving and phase_step>=0 and phase_step<.5:
			# Retiming towards a new footfall pattern must never rewind a
			# leg or cut its swing short when walk/trot/canter weights change.
			var expected = fposmod(float(last_cycles[index])+phase_step,1)
			var error = wrapf(cycle-expected,-.5,.5)
			cycle = fposmod(expected+clampf(error,-phase_step*.25,phase_step*.25),1)
		if cycle<float(last_cycles[index])-.5 or reset_cycles:
			planted_feet[index] = INF
			early_release[index] = false
			swing_starts[index] = Vector2.INF
			if reset_cycles:
				last_feet[index] = Vector2.INF
				previous_contacts[index] = false
		var leg_pose: Dictionary
		# Once in swing the trajectory below supplies the only foot target.
		# At touchdown we still solve the unanchored chain before pinning it:
		# the foreleg may have run out of reach and need an early release.
		var in_swing = moving and early_release[index] and swing_starts[index].is_finite() and not is_finite(planted_feet[index])
		if not in_swing:
			leg_pose = Gait.leg(index,stride_phase,speed,moving,stability,INF,Vector2.INF,drive,-1,cycle,leg_body)
		if moving and not early_release[index] and leg_pose.contact:
			if not is_finite(planted_feet[index]):
				planted_feet[index] = position.x+leg_pose.foot.x*facing
			leg_pose = Gait.leg(index,stride_phase,speed,true,stability,(planted_feet[index]-position.x)*facing,Vector2.INF,drive,-1,cycle,leg_body)
			if not leg_pose.contact:
				early_release[index] = true
				release_cycles[index] = cycle
		if moving and (early_release[index] or not leg_pose.contact):
			if is_finite(planted_feet[index]) or not swing_starts[index].is_finite():
				swing_starts[index] = last_feet[index] if last_feet[index].is_finite() else Vector2(position.x+leg_pose.foot.x*facing,leg_pose.foot.y)
				release_cycles[index] = cycle if leg_pose.nominal_contact else minf(cycle,float(leg_pose.duty))
				swing_durations[index] = maxf(.08,(1-cycle)/cadence)
			# Once lifted, finish the swing. A slower gait's longer duty must
			# not replant a hoof halfway through the air on the following tick.
			early_release[index] = true
			planted_feet[index] = INF
			var progress = clampf((cycle-float(release_cycles[index]))/maxf(.01,1.0-float(release_cycles[index])),0,1)
			var reach = maxf(0,speed)/cadence*Gait.leg_duty(index,blend)*.5
			var target_x = Gait.rest_foot(index).x+reach
			var trajectory = Gait._swing_point(index>=2,progress,reach,Gait.leg_lift(index>=2,blend,speed),blend.z+blend.w)
			var protraction = (trajectory.x+reach)/maxf(1,2.0*reach)
			# Aim the swing at where the body WILL be at landing. Chasing the
			# body's current position made every step stall then whip forward.
			# Recompute remaining time from the current continuous cycle. A
			# duration captured near standstill can be >3s; after acceleration
			# it predicted a landing far beyond reach, then whipped back late.
			var remaining_travel = speed*(1-cycle)/cadence
			var landing_x = position.x+(target_x+remaining_travel)*facing
			var foot = Vector2((lerpf(swing_starts[index].x,landing_x,protraction)-position.x)*facing,lerpf(swing_starts[index].y,Gait.GROUND,progress)+trajectory.y)
			leg_pose = Gait.leg(index,stride_phase,speed,true,stability,INF,foot,drive,progress,cycle,leg_body)
			leg_pose.contact = false
		if moving and leg_pose.contact and not previous_contacts[index]:
			landed.append(index)
		previous_contacts[index] = leg_pose.contact if moving else false
		last_cycles[index] = cycle
		last_feet[index] = Vector2(position.x+leg_pose.foot.x*facing,leg_pose.foot.y)
		leg_poses.append(leg_pose)
	previous_stride_phase = stride_phase
	cycles_initialized = moving
	if moving and delta>0 and delta<.2:
		for index in landed:
			hoof_contact.emit(index)
	_advance_tunic140(delta,speed if moving else 0.0,moving and reset_cycles)
	_advance_armor_motion(delta,reset_cycles)
	_advance_recoil(delta)
	queue_redraw()

# The belt pins the shirt. Only the fabric below it follows the relative
# air flow, vertical acceleration of the saddle and the rider's deceleration.
var hem140=Vector2.ZERO
var hem_rate140=Vector2.ZERO
var hem_last140=Vector2.INF
var hem_prev_speed140=0.0
var shoulder_lift140=Vector2.ZERO

func _advance_tunic140(dt:float,speed:float,reset:bool)->void:
	if dt<=0:return
	var id=str(fighter.get("stats",{}).get("armor_art",""))
	if not Common.CLOTH.has(id) or reset or dt>.16:
		hem140=Vector2.ZERO
		hem_rate140=Vector2.ZERO
		hem_last140=Vector2.INF
		hem_prev_speed140=speed
		return
	var saddle:Vector2=Model.gait_pose(fighter).offset
	if not hem_last140.is_finite():hem_last140=saddle
	var rebound=clampf((saddle.y-hem_last140.y)/dt,-90,90)
	var accel=clampf((speed-hem_prev_speed140)/dt,-370,370)
	hem_last140=saddle
	hem_prev_speed140=speed
	var weight=Common.DRAPE140.get(id,1.0)
	var wind=clampf(speed/480.0,0,1.2)
	var goal=Vector2(-6.2*wind*wind-accel*.007,-3.0*wind-rebound*.045-absf(impact_recoil)*3.0)*weight
	_integrate_hem140(dt,goal)

func take_fabric140(previous)->void:
	hem140=previous.hem140
	hem_rate140=previous.hem_rate140

func fall_fabric140(dt:float,body_angle:float,ground_time:float)->void:
	var id=str(fighter.get("stats",{}).get("armor_art",""))
	if not Common.CLOTH.has(id):return
	# Work in the same mirrored torso frame as the garment. Contact with
	# the ground damps loose fabric without exerting forces on the rider.
	var gravity=Vector2.DOWN.rotated(-body_angle)*Vector2(fighter.direction,1)
	var slack=3.5*Common.DRAPE140[id]*(1.0-smoothstep(0.0,.26,ground_time))
	_integrate_hem140(dt,gravity*slack)

func _integrate_hem140(dt:float,goal:Vector2)->void:
	if dt<=0:return
	# Short substeps keep the same underdamped return even on slow frames.
	var steps=ceili(dt*120.0)
	var h=dt/steps
	for i in steps:
		hem_rate140+=((goal-hem140)*188.0-hem_rate140*19.0)*h
		hem140+=hem_rate140*h
	hem140=hem140.clamp(Vector2(-11,-9),Vector2(4,4))

func _dress_point140(p:Vector2)->Vector2:
	var x=clampf(p.x/47.0,-1,1)
	var top=1.0-smoothstep(-86,-36,p.y)
	var shoulder=(shoulder_lift140.x if x<0 else shoulder_lift140.y)*absf(x)*top
	var hem=smoothstep(-25,10,p.y)
	var rear=(1.0-x)*.5
	# Narrow the cap of the shirt inside the sleeve. Keep belt width and
	# the opening at the throat fixed when either shoulder is raised.
	var contour=smoothstep(-95,-67,p.y)*(1.0-smoothstep(-67,-31,p.y))
	var wing=hem*(.42+.58*rear)
	return Vector2(-x*contour*5.5+hem140.x*wing,-shoulder+hem140.y*wing)

func _advance_armor_motion(delta: float, reset: bool = false) -> void:
	# One quiet clatter as the actual saddle finishes compressing and rises.
	# Trot has two support beats; canter/gallop has one. No extra clock/RNG,
	# and no dependence on camera shake or whether the spur button is held.
	if delta<=0.0: return
	if not fighter.has("stats"):
		# A view may exist before its fighter is assigned. Keep the optional
		# riding layer dormant instead of asking rule geometry for empty data.
		armor_previous_height = INF
		armor_previous_velocity = 0.0
		armor_compression_peak = 0.0
		armor_cooldown = 0.0
		return
	armor_cooldown = maxf(0.0,armor_cooldown-delta)
	var height = float(Model.gait_pose(fighter).offset.y)
	if reset or not moving or bool(fighter.get("ko",false)) or bool(fighter.get("dead",false)) or float(fighter.get("speed",0))<80.0 or delta>=.2:
		armor_previous_height = height
		armor_previous_velocity = 0.0
		armor_compression_peak = 0.0
		return
	if not is_finite(armor_previous_height):
		armor_previous_height = height
		return
	var velocity = (height-armor_previous_height)/delta
	armor_previous_height = height
	if velocity>0.0:
		armor_compression_peak = maxf(armor_compression_peak,velocity)
	elif armor_previous_velocity>0.0:
		if armor_cooldown<=0.0 and armor_compression_peak>8.0:
			armor_motion.emit(clampf(armor_compression_peak/56.0,.12,1.0))
			armor_cooldown = .18
		armor_compression_peak = 0.0
	armor_previous_velocity = velocity

func _advance_recoil(delta: float) -> void:
	snap163=minf(1.0,snap163+maxf(0.0,delta)/.25) if fighter.get("broken",false) else 0.0
	# Contact adds momentum; the mesh never jumps to a new weapon/guard pose.
	# Stable small game-time steps keep recoil independent of render rate.
	var remaining = minf(delta,.25)
	while remaining>0.000001:
		var dt = minf(remaining,1.0/120.0)
		impact_velocity += (-310.0*impact_recoil-25.0*impact_velocity)*dt
		lance_velocity += (-520.0*lance_recoil-22.0*lance_velocity)*dt
		shield_velocity += (-460.0*shield_recoil-28.0*shield_velocity)*dt
		impact_recoil += impact_velocity*dt
		lance_recoil += lance_velocity*dt
		shield_recoil += shield_velocity*dt
		remaining -= dt

func receive_impact(strength: float, on_shield: bool) -> void:
	impact_velocity = minf(impact_velocity+clampf(strength,0,1)*(30.0 if on_shield else 52.0),60.0)
	if on_shield:
		shield_velocity = minf(shield_velocity+clampf(strength,0,1)*48.0,56.0)

func receive_lance_contact(strength: float) -> void:
	lance_velocity = minf(lance_velocity+clampf(strength,0,1)*40.0,46.0)

func receive_contact(event: Dictionary) -> void:
	var zone = str(event.zone)
	var pose = arm_pose(fighter)
	var surface = contact_surface122(pose,fighter,zone)
	contact_mark = {"zone":zone,"age":0.0,"local":Vector2(event.get("contact_local",Vector2.ZERO)) if zone=="shield" else surface.affine_inverse()*Vector2(event.position),
		"color":ContactCues.contact_color(event),"region":str(event.get("shield_region","face")),"glanced":bool(event.get("glanced",false))}

static func contact_surface122(pose: Dictionary, value: Dictionary, zone: String) -> Transform2D:
	# The same frames draw the actual shield, helmet and torso, including the
	# articulated detached pose. Model.shield_transform(value) is mounted/world
	# geometry and is stale once a FallenRider owns the body.
	return shield_pose_transform(pose,value) if zone=="shield" else (head_transform(pose,value) if zone=="head" else Transform2D(pose.torso_transform))

func contact_trace122(pose: Dictionary, origin: Vector2 = Vector2.ZERO) -> Dictionary:
	if contact_mark.is_empty() or detached_far_only: return {}
	var zone = str(contact_mark.zone)
	# Fragments already carry the break cue. Do not keep a glowing outline on
	# a full shield that no longer exists, either mounted or after detachment.
	if zone=="shield" and float(fighter.get("shield",0.0))<=0.0: return {}
	var age = float(contact_mark.age)
	if age>=.62: return {}
	var surface = contact_surface122(pose,fighter,zone)
	surface.origin -= origin
	var point: Vector2 = contact_mark.local
	var alpha = 1.0-smoothstep(.24,.62,age)
	var color = Color(contact_mark.color,alpha)
	var strokes: Array[PackedVector2Array] = []
	var style = "body"
	if zone=="shield":
		style = str(contact_mark.get("region","face"))
		if style=="rim":
			var outline = Shield.polygon(str(fighter.stats.get("shield_shape","kite")),float(fighter.stats.get("shield_scale",1.0)))
			var nearest = 0
			var distance = INF
			for i in range(outline.size()):
				var candidate = Geometry2D.get_closest_point_to_segment(point,outline[i],outline[(i+1)%outline.size()]).distance_squared_to(point)
				if candidate<distance:
					distance = candidate
					nearest = i
			var a = outline[nearest]
			var b = outline[(nearest+1)%outline.size()]
			var along = (b-a).normalized()
			var spot = Geometry2D.get_closest_point_to_segment(point,a,b)
			strokes.append(PackedVector2Array([spot-along*minf(13,spot.distance_to(a)),spot+along*minf(13,spot.distance_to(b))]))
			var outward = spot.normalized()
			for offset in [-4.0,4.0]:
				strokes.append(PackedVector2Array([spot+along*offset+outward*3,spot+along*offset+outward*9]))
		elif style=="center" and not bool(contact_mark.get("glanced",false)):
			# A compact, broken pressure ring distinguishes a square shield-heart
			# strike without falsely lighting its nearest edge as before.
			for quadrant in range(4):
				var arc = PackedVector2Array()
				for sample in range(4):
					arc.append(point+Vector2.from_angle(quadrant*PI*.5+.16+sample*.40)*10)
				strokes.append(arc)
		else:
			style = "glance" if bool(contact_mark.get("glanced",false)) else "face"
			for offset in [-4.0,4.0]:
				strokes.append(PackedVector2Array([point+Vector2(-7,offset+4),point+Vector2(7,offset-4)]))
	else:
		if bool(contact_mark.get("glanced",false)):
			style = "glance"
			strokes.append(PackedVector2Array([point+Vector2(-8,5),point+Vector2(8,-5)]))
		else:
			for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				strokes.append(PackedVector2Array([point+direction*4,point+direction*10]))
	return {"zone":zone,"style":style,"point":point,"surface":surface,"color":color,"alpha":alpha,"strokes":strokes}

func _draw_contact_trace(pose: Dictionary, origin: Vector2, offset148:=Vector2.ZERO) -> void:
	# A confirmed surface mark, never a prediction. Follow the struck part
	# through recoil AND the same-body fall instead of losing the strongest hit.
	var trace = contact_trace122(pose,origin-offset148)
	if trace.is_empty(): return
	var surface:Transform2D=trace.surface
	if contact_mark.zone=="shield":surface=surface*guard_turn155(fighter,arm_support145)
	draw_set_transform_matrix(surface)
	for stroke in trace.strokes:
		draw_polyline(stroke,Color(.08,.10,.09,float(trace.alpha)),5)
		draw_polyline(stroke,trace.color,2.5)

func draw_part(part: String, destination: Rect2, color: Color = Color.WHITE) -> void:
	draw_texture_rect_region(ATLAS,destination,PARTS[part],color)

func _draw() -> void:
	var trace_started=Trace099.begin()
	_draw_measured099()
	Trace099.measure("rider_draw",trace_started)
	if Trace099.enabled:
		Trace099.measure("draw_lance115" if lance_only else ("draw_fallen_far115" if detached_far_only else "draw_fallen_main115") if not detached_pose.is_empty() else "draw_mounted115",trace_started)

func _draw_measured099() -> void:
	# A redraw queued just before minimization must also be discarded.
	if WindowActivity.suspended():
		return
	if fighter.is_empty():
		return
	if lance_only:
		# The stock clears the sleeve progressively as the fingers open.
		var exposed=lerpf(stock_depth148,Lance.BUTT145,smoothstep(.0,.10,clock-release_clock148))
		_draw_lance(Vector2.ZERO,0.0,Model.lance_render_length(fighter),bool(fighter.broken),Lance.Layer.WHOLE,exposed)
		return
	var tier = int(fighter.stats.get("armor_tier",0))
	var head_tier = int(fighter.stats.get("helmet_tier",0))
	var design = str(fighter.stats.get("heraldry","bend"))
	var armor_red = bool(fighter.stats.get("armor_red",red))
	var next_key = "%d/%d/%s/%s/%s/%s/%s/%d" % [tier,head_tier,design,armor_red,fighter.stats.get("gilt",false),fighter.stats.get("armor_art",""),fighter.stats.get("helmet_art",""),int(fighter.direction)]
	if next_key != art_key:
		art_key = next_key
		cloth_id139 = str(fighter.stats.get("armor_art",""))
		cloth_colors139 = Common.CLOTH.get(cloth_id139,[])
		# ART-090: battle-size sprites; cloth armours carry the rider's arms.
		torso_texture = Art.battle_torso_for(fighter.stats,design,int(fighter.direction),armor_red)
		# Battle sprites already include their armour detail. The old per-draw
		# check loaded the large catalogue plate solely to return without
		# drawing it. Retain the original fallback test only for legacy art.
		torso_has_authored_detail = torso_texture is CanvasTexture or Art.equipment_texture(fighter.stats,"armor")!=null
		head_texture = Art.battle_helmet_for(fighter.stats)
		shield_texture = null if fighter.stats.has("shield_shape") else Art.shield(design)
	var facing = int(fighter.direction)
	if not detached_pose.is_empty():
		if detached_far_visible or detached_far_only:
			draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
			_draw_seated_leg(detached_legs.far,Color(.63,.66,.69),false)
		if not detached_far_only:
			_draw_rider(detached_pose,detached_legs,Vector2.ZERO)
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
	if horse_skin==null:
		horse_skin = HorseSkin.new()
		far_hind_skin = HorseSkin.new("hind")
		far_fore_skin = HorseSkin.new("fore")
	var horse_pose = _visual_body()
	var cloth_style = str(fighter.stats.get("caparison_style","none"))
	# EQUIP-067: facing left mirrors the horse; the bend uses a pre-mirrored
	# cloth so it stays dexter chief to sinister base on screen.
	var cloth_design = preload("res://scripts/visual/heraldry.gd").mirrored_key(design,int(fighter.direction))
	var coat_key = str(fighter.stats.get("horse_coat","bay"))+"/"+cloth_style+"/"+cloth_design
	if horse_coat_key!=coat_key:
		var coat_name = str(fighter.stats.get("horse_coat","bay"))
		for skin in [horse_skin,far_hind_skin,far_fore_skin]:
			skin.set_coat(coat_name)
		horse_skin.set_caparison(cloth_style,cloth_design)
		horse_coat_key=coat_key
	# Independent coat textures carry markings; do not tint the saddle/white socks.
	var horse_tint = Color(1,1,1,horse_opacity)
	var seated = seated_leg_pose(fighter)
	var rider_visible = not bool(fighter.get("unseated",fighter.get("ko",false)))
	_draw_horse_leg(0,horse_tint.darkened(.29))
	_draw_horse_leg(2,horse_tint.darkened(.25))
	# A straddling rider's far thigh and shin are behind the horse barrel.
	# Drawing both after the barrel made the rider appear side-saddle.
	if rider_visible:
		_draw_seated_leg(seated.far,Color(.63,.66,.69),false)
	var hind_pose = _horse_leg_pose(1)
	var fore_pose = _horse_leg_pose(3)
	horse_skin.update(horse_pose,hind_pose,fore_pose)
	horse_skin.draw(self,horse_tint)
	if fighter.stats.get("horse_coat","")=="donkey":
		var poll = HorseSkin.neck_point(Vector2(1310,104),horse_pose)
		var angle = float(horse_pose.pitch)+float(horse_pose.neck)+float(horse_pose.get("head",0))
		Common.donkey_ears(self,poll,angle,float(fighter.get("gait_phase",0)),float(fighter.get("motion_drive",0)),horse_tint)
	var muzzle = HorseSkin.muzzle_point(horse_pose)
	var rein_hand = (Model.shield_grip(fighter)-Vector2(fighter.x,fighter.get("lane_y",0)))*Vector2(facing,1)
	if fighter.get("ko",false) or fighter.get("dead",false):
		rein_hand = Model.HIP+Vector2(8,20)+horse_pose.offset
	# Reins give on a driving launch and go taut when the horse is checked.
	var rein_sag = 20.0+6.0*float(horse_pose.get("push",0.0))-17.0*float(horse_pose.get("brake",0.0))
	draw_polyline(PackedVector2Array([muzzle,muzzle.lerp(rein_hand,.55)+Vector2(0,rein_sag),rein_hand]),Color(Color("493628"),horse_opacity),2.5,true)
	if not rider_visible:
		draw_set_transform(Vector2.ZERO)
		return
	_draw_rider(arm_pose(fighter),seated,Vector2(float(fighter.x),float(fighter.get("lane_y",0.0))))

var torso_deform115 = Transform2D.IDENTITY
var cloth_floor117 = INF
var cloth_torso_frame117 = Transform2D.IDENTITY
var cloth_up117 = Vector2.UP

func _draw_rider(pose: Dictionary, seated: Dictionary, origin: Vector2) -> void:
	torso_deform115 = pose.get("pelvis_deform",Transform2D.IDENTITY)
	var facing = int(fighter.direction)
	var head_tier = int(fighter.stats.get("helmet_tier",0))
	var design = str(fighter.stats.get("heraldry","bend"))
	var torso_transform: Transform2D = pose.torso_transform
	torso_transform.origin -= origin
	if cloth_floor117!=INF:
		cloth_torso_frame117=Transform2D(get_parent().rotation,get_parent().position)*torso_transform
		cloth_up117=cloth_torso_frame117.affine_inverse().basis_xform(Vector2.UP)
	var torso_inverse: Transform2D = pose.torso_transform.affine_inverse()
	var right_arm = _arm_in_space(pose.right,torso_inverse)
	var left_arm = _arm_in_space(pose.left,torso_inverse)
	_tailor_arm140("right",right_arm,torso_inverse)
	_tailor_arm140("left",left_arm,torso_inverse)
	var mirror145=Vector2(facing,1)
	var hand_local:Vector2=(torso_transform*Vector2(right_arm.get("weapon_base145",right_arm.hand)))*mirror145
	var shaft_angle:float=(torso_transform.basis_xform(Vector2(right_arm.get("shaft140",Vector2.RIGHT)))*mirror145).angle()
	var shaft_length:float=right_arm.get("weapon_length145",0.0)
	var drape_thigh=not cloth_colors139.is_empty() or cloth_id139 in Common.ARMOUR158
	if drape_thigh:
		# Hose underneath a split riding tunic fills the pelvis even when
		# the two thighs turn apart. Keep the waist socket inside the belt.
		var mirror=Vector2(facing,1)
		var waist=torso_transform*(torso_deform115*Vector2(0,-14))
		draw_set_transform(Vector2.ZERO)
		for joint in [seated.far.hip,seated.near.hip]:
			var hip=Vector2(joint)*mirror
			draw_line(waist,hip,Common.HOSE[0],22)
			draw_circle(hip,10.5,Common.HOSE[0])
			draw_line(waist,hip,Common.HOSE[1],19)
			draw_circle(hip,9,Common.HOSE[2])
		draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
		_draw_seated_leg(seated.near,Color.WHITE,true)
	draw_set_transform_matrix(torso_transform)
	var head_fit = HeadFit.layout(fighter.stats)
	var head_draw_transform = head_transform(pose,fighter)
	head_draw_transform.origin -= origin
	var appearance: Dictionary = fighter.stats.get("appearance",Face.Appearance.variant(hash(str(fighter.stats.get("armor_color",""))+str(fighter.stats.get("shield_color","")))))
	draw_set_transform_matrix(torso_transform)
	_draw_pose_neck(pose,head_fit,appearance,facing)
	var draw_torso115=Trace099.begin()
	if not cloth_colors139.is_empty():
		shoulder_lift140=Vector2(Common.lift140(left_arm),Common.lift140(right_arm))
	_draw_impact_torso()
	if not cloth_colors139.is_empty():
		Common.tailoring143(self,cloth_id139,_torso_surface_point)
		Common.yoke(self,facing,right_arm,cloth_colors139,Color.WHITE,true)
	Trace099.measure("draw_torso115",draw_torso115)
	var draw_armor115=Trace099.begin()
	_draw_armor_detail()
	Trace099.measure("draw_armor115",draw_armor115)
	# A body contact belongs on the armour, behind hands, weapon and shield.
	# Drawing it as a final overlay made a later raised shield appear struck.
	var mark_zone = str(contact_mark.get("zone",""))
	if mark_zone in ["body","flank"]: _draw_contact_trace(pose,origin)
	draw_set_transform_matrix(torso_transform)
	# The shield arm reaches across the breastplate. The shield face
	# comes forward of the stock on both mirrored three-quarter views.
	_draw_anatomical_arm("left",left_arm,Color(.89,.91,.93),true,false)
	_draw_pose_neck(pose,head_fit,appearance,facing)
	var draw_collar115=Trace099.begin()
	if cloth_colors139.is_empty():
		HeadFit.draw_collar_lip(self,head_fit,torso_texture,_torso_surface_point)
	else:
		Common.collar140(self,cloth_colors139,cloth_id139,facing)
	Trace099.measure("draw_collar115",draw_collar115)
	draw_set_transform_matrix(head_draw_transform)
	var helmet_art = Art.descriptor(fighter.stats,"helmet")
	var head_box: Rect2 = Common.hat_box(head_fit.helmet,str(fighter.stats.get("helmet_art","")))
	if not helmet_art.is_empty() and head_texture!=null:
		var hat_id := str(fighter.stats.get("helmet_art",""))
		Common.lining143(self,hat_id)
		if hat_id=="de_helmet_5":HeadFit.lining152(self,head_box)
		if bool(helmet_art.get("open_face",false)):
			Face.draw_mounted_face(self,appearance,head_fit,bool(fighter.get("unconscious",false)))
		if hat_id=="de_helmet_5":
			HeadFit.draw_burgonet152(self,head_texture,head_box)
		else:
			draw_texture_rect(head_texture,head_box,false)
		Common.facing_trim143(self,hat_id)
	elif head_tier==0:
		Face.draw_head(self,appearance,head_tier,Color(str(fighter.stats.get("helmet_color","8e999c"))),head_box,bool(fighter.get("unconscious",false)))
	else:
		# Keep enclosed/gilt equipment intact; it naturally hides facial detail.
		draw_texture_rect(head_texture,head_box,false)
		if fighter.stats.has("helmet_color"):
			draw_line(Vector2(-20,-109),Vector2(20,-109),Color(str(fighter.stats.helmet_color)),3)
	if mark_zone=="head": _draw_contact_trace(pose,origin)
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
	var draw_leg115=Trace099.begin()
	if not drape_thigh:_draw_seated_leg(seated.near,Color.WHITE,true)
	Trace099.measure("draw_leg115",draw_leg115)
	draw_set_transform_matrix(torso_transform)
	_draw_anatomical_arm("left",left_arm,Color(.89,.91,.93),false,true)
	# The inner grip turns with the shield, never with the camera.
	var handle=torso_inverse.basis_xform(shield_pose_transform(pose,fighter).y).normalized()
	draw_line(left_arm.palm140-handle*8,left_arm.palm140+handle*8,Color("30251e"),5)
	_draw_grip("left",left_arm,Color(.86,.88,.90) if facing==1 else Color.WHITE)
	for wound in fighter.get("wounds",[]):
		var mark = Vector2(-18,-125) if wound.zone=="head" else Vector2(-25,-50)
		draw_line(mark,mark+Vector2(10,12),Color("35352f"),2)
		if blood_enabled:
			var stain = Vector2(0,-106 if head_tier==0 else -84) if wound.zone=="head" else Vector2(-8,-48)
			for offset in [Vector2.ZERO,Vector2(7,7),Vector2(-4,13)]:
				draw_circle(stain+offset,2.5,Color("69251e"))
	var shield_transform = visible_shield148(pose,left_arm)
	shield_transform.origin -= origin
	draw_equipped150(right_arm,torso_transform,hand_local,shaft_angle,shaft_length,shield_transform,design)
	if mark_zone=="shield": _draw_contact_trace(pose,origin,shield_transform.origin+origin-shield_pose_transform(pose,fighter).origin)
	draw_set_transform(Vector2.ZERO)

# The shield is in front of the breast. Its rim can cover the inboard
# end of the stock, while the gripping hand stays clear on the outside.
func draw_equipped150(arm:Dictionary,torso:Transform2D,base:Vector2,angle:float,length:float,shield:Transform2D,design:String)->void:
	draw_weapon149(arm,torso,base,angle,length)
	draw_set_transform_matrix(shield)
	var draw_shield115=Trace099.begin()
	_draw_shield(Vector2.ZERO,design)
	Trace099.measure("draw_shield115",draw_shield115)

# The lance runs in front of the complete right sleeve and elbow.
# Fingers close over the grip in both views. A released hand is drawn bare.
func draw_weapon149(arm:Dictionary,torso:Transform2D,base:Vector2,angle:float,length:float,wood:=true)->void:
	draw_set_transform_matrix(torso)
	_draw_anatomical_arm("right",arm,Color.WHITE,true,true)
	if detached_lance_visible:
		ArmArt.stock_support151(self,arm,float(fighter.direction),not cloth_colors139.is_empty())
	if detached_lance_visible and wood:
		var mirror=Vector2(fighter.direction,1)
		draw_set_transform(Vector2.ZERO,0,mirror)
		_draw_lance(base,angle,length,bool(fighter.broken),Lance.Layer.REAR,arm.pocket_depth148)
		_draw_lance(base,angle,length,bool(fighter.broken),Lance.Layer.FRONT)
		draw_set_transform_matrix(torso)
	_draw_grip("right",arm,Color.WHITE)

func _draw_flexible_horse_part(part: String, rectangle: Rect2, bend: float, tint: Color, head: bool) -> void:
	# Skin the existing texture along the neck/tail. The neck base stays in
	# the chest while the skull is rigid; tail tips lag progressively behind.
	var region: Rect2 = HorseArt.PARTS[part]
	for row in range(8):
		var vertices = PackedVector2Array()
		var uv = PackedVector2Array()
		for corner in [Vector2(0,row/8.0),Vector2(1,row/8.0),Vector2(1,(row+1)/8.0),Vector2(0,(row+1)/8.0)]:
			var point = rectangle.position+rectangle.size*corner
			var weight = maxf(smoothstep(15,-65,point.y),smoothstep(0,35,point.x)) if head else corner.y
			vertices.append(point.rotated(bend*weight))
			uv.append((region.position+region.size*corner)/HorseArt.legacy_atlas().get_size())
		draw_polygon(vertices,PackedColorArray([tint]),uv,HorseArt.legacy_atlas())

func _draw_horse_leg(index: int, tint: Color, _upper: bool = true, _lower: bool = true) -> void:
	if index not in [0,2]:
		return
	var pose = _horse_leg_pose(index)
	var skin = far_hind_skin if index==0 else far_fore_skin
	skin.update(_visual_body(),pose,pose)
	skin.draw(self,tint)

func _visual_body() -> Dictionary:
	if leg_poses.size()==4 and not visual_pose.is_empty():
		return visual_pose
	# Before the first process tick: same construction as _process.
	var speed = float(fighter.get("speed",0.0))
	var drive = float(fighter.get("motion_drive",0.0))
	var inertia = Model.seat_inertia(fighter)
	return Gait.visual(Gait.body(stride_phase,speed,moving,float(fighter.stats.get("stability",1.0)),drive,Condition.fatigue(float(fighter.get("stamina",100.0))),inertia),stride_phase,speed,moving,drive,inertia,clock,float(fighter.get("unsteady",0.0)),float(fighter.get("reaction_horse",0.0)))

func _horse_leg_pose(index: int) -> Dictionary:
	if leg_poses.size()==4:
		return leg_poses[index]
	# _process already solved and planted all four legs. Only solve here when
	# drawing before the first process tick; do not discard a fresh IK solve.
	return Gait.leg(index,stride_phase,float(fighter.get("speed",210.0)),moving,float(fighter.stats.get("stability",1.0)),INF,Vector2.INF,float(fighter.get("motion_drive",0.0)))

func _draw_horse_upper(part: String, start: Vector2, middle: Vector2, end: Vector2, width: float, tint: Color) -> void:
	# One continuous muscle skin over shoulder/elbow or hip/stifle. Repeating
	# the complete upper-leg sprite twice produced round pasted-on joints.
	var region: Rect2 = HorseArt.PARTS[part]
	var joints: Array = HorseArt.JOINTS[part]
	# Root caps are buried in the body; exclude spare atlas pixels above them.
	var old_bottom = region.end.y
	region.position.y = joints[0].y-8
	region.size.y = old_bottom-region.position.y
	var split = start.distance_to(middle)/(start.distance_to(middle)+middle.distance_to(end))
	var first_axis = (middle-start).normalized()
	var second_axis = (end-middle).normalized()
	for row in range(12):
		var vertices = PackedVector2Array()
		var uv = PackedVector2Array()
		for corner in [Vector2(0,row/12.0),Vector2(1,row/12.0),Vector2(1,(row+1)/12.0),Vector2(0,(row+1)/12.0)]:
			var pixel = region.position+region.size*corner
			var t = (pixel.y-joints[0].y)/(joints[1].y-joints[0].y)
			var center = start.lerp(middle,t/split) if t<split else middle.lerp(end,(t-split)/(1-split))
			var tangent = first_axis.lerp(second_axis,smoothstep(split-.15,split+.15,t)).normalized()
			var transverse = pixel.x-lerpf(joints[0].x,joints[1].x,t)
			vertices.append(center+Vector2(tangent.y,-tangent.x)*transverse*width/float(HorseArt.WIDTHS[part]))
			uv.append(pixel/HorseArt.legacy_atlas().get_size())
		for triangle in [[0,1,2],[0,2,3]]:
			var points = PackedVector2Array([vertices[triangle[0]],vertices[triangle[1]],vertices[triangle[2]]])
			# A folded strip can briefly collapse to a line during idle breathing.
			# It has no visible surface and cannot be triangulated by the renderer.
			if triangle_has_area(points):
				draw_polygon(points,PackedColorArray([tint]),PackedVector2Array([uv[triangle[0]],uv[triangle[1]],uv[triangle[2]]]),HorseArt.legacy_atlas())

static func triangle_has_area(points: PackedVector2Array) -> bool:
	if points.size()!=3:
		return false
	for point in points:
		if not point.is_finite():
			return false
	return absf((points[1]-points[0]).cross(points[2]-points[0]))>.01

func _draw_horse_bone(part: String, start: Vector2, end: Vector2, width: float, tint: Color) -> void:
	# Map measured joint centers, not the rectangle corners, onto the bones.
	# This is what prevents detached knees/hooves when an atlas has padding.
	var region: Rect2 = HorseArt.PARTS[part]
	var joints: Array = HorseArt.JOINTS[part]
	var source_axis: Vector2 = (joints[1]-joints[0]).normalized()
	var source_side = Vector2(-source_axis.y,source_axis.x)
	var axis = (end-start).normalized()
	var side = Vector2(-axis.y,axis.x)
	var ratio = start.distance_to(end)/joints[0].distance_to(joints[1])
	# Transverse anatomy is independent of bone length. Short pasterns and
	# shoulder segments must not shrink into matchsticks as they articulate.
	var thickness = width/float(HorseArt.WIDTHS[part])
	var vertices = PackedVector2Array()
	var uv = PackedVector2Array()
	for corner in [region.position,Vector2(region.end.x,region.position.y),region.end,Vector2(region.position.x,region.end.y)]:
		var relative: Vector2 = corner-joints[0]
		vertices.append(start+axis*relative.dot(source_axis)*ratio+side*relative.dot(source_side)*thickness)
		uv.append(corner/HorseArt.legacy_atlas().get_size())
	draw_polygon(vertices,PackedColorArray([tint,tint,tint,tint]),uv,HorseArt.legacy_atlas())

static func seated_leg_pose(value: Dictionary) -> Dictionary:
	if value.has("_body_pose115"):
		var legs: Dictionary=value._body_pose115.legs.duplicate(true)
		var origin=Vector2(float(value.x),float(value.get("lane_y",0.0)))
		var mirror=Vector2(int(value.direction),1)
		for side in ["near","far"]:
			for key in ["hip","knee","ankle","foot","bar","stirrup"]:
				legs[side][key]=(Vector2(legs[side][key])-origin)*mirror
		return legs
	var body=Model.gait_pose(value)
	return Rig115.seated_legs(value,body,Model.HIP+Model.saddle_offset(value),Model.HIP+Vector2(body.offset),Model.seat_inertia(value),Model.seat_lift(value))

func _draw_seated_leg(pose: Dictionary, tint: Color, near: bool) -> void:
	# Measured joints from the existing rider atlas; keep the decorative
	# thigh and boot, but give their knee a shared attachment.
	# The leather hangs from the saddle bar, not from the rider's moving seat.
	var strap_top: Vector2 = pose.get("bar",pose.hip+Vector2(-3,-1))
	var stirrup: Vector2 = pose.get("stirrup",pose.ankle+Vector2(9,11))
	var stirrup_tint = Color(tint,tint.a*stirrup_alpha)
	draw_line(strap_top,stirrup,Color("30261d")*stirrup_tint,4)
	draw_line(strap_top+Vector2(1,0),stirrup+Vector2(1,0),Color("805b34")*stirrup_tint,2)
	# Back the bend first, so the overlap never cuts through the rivet.
	draw_circle(pose.knee,11.5,Color("241d22")*tint)
	if cloth_id139 in Common.ARMOUR158:
		Common.thigh158(self,pose,cloth_id139,tint)
	elif cloth_colors139.is_empty():
		_draw_rider_leg_patch(Rect2(687,633,204,117),Vector2(749,663),Vector2(823,748),pose.hip,pose.knee,.35,tint,true)
	else:
		Common.fabric(self,pose.hip,pose.knee,16,Common.HOSE,tint,false)
	_draw_boot115(pose,tint)
	if not cloth_colors139.is_empty():
		Common.hose_knee151(self,pose,tint)
	_draw_leg_ornament(pose,tint)
	var loop = PackedVector2Array([stirrup+Vector2(-9,-7),stirrup+Vector2(-12,9),stirrup+Vector2(14,9),stirrup+Vector2(10,-7)])
	draw_polyline(loop,Color("242b2b")*stirrup_tint,4)
	draw_line(stirrup+Vector2(-10,8),stirrup+Vector2(12,8),Color("9b9d8d")*stirrup_tint,2)
	if near:
		draw_line(pose.hip+Vector2(-9,0),pose.hip+Vector2(9,4),Color("b38e47"),3)

func _draw_boot115(pose: Dictionary, tint: Color) -> void:
	# Fixed skin topology, shared vertices and the original texture. An ankle
	# fold can make a wide four-corner strip concave/self-overlap: asking the
	# polygon triangulator to rediscover its topology dropped entire strips.
	# Explicit triangles keep the connected cloth/boot skin across that fold.
	if boot_vertices115.is_empty():
		var rows=Rig115.BOOT_ROWS115
		var columns=Rig115.BOOT_COLUMNS115
		var source_axis := Vector2(-19,114)
		var across := Vector2(-source_axis.y,source_axis.x).normalized()
		for y in rows:
			for col in columns.size():
				var x=Rig115.boot_x158(col,y)
				var offset := Vector2(x,y)-Vector2(823,748)
				var along := offset.dot(source_axis)/source_axis.length_squared()
				boot_vertices115.append(Vector2(along,offset.dot(across)*Rig115.boot_scale151(y)))
				boot_weights126.append(smoothstep(-.18,0.0,along-1.0))
				boot_uv115.append(Vector2(x,y)/ATLAS.get_size())
		for row in range(rows.size()-1):
			for column in range(columns.size()-1):
				var a=row*columns.size()+column;var b=a+columns.size()
				boot_indices115.append_array(PackedInt32Array([a,a+1,b+1,a,b+1,b]))
	var points=PackedVector2Array();points.resize(boot_vertices115.size())
	var limb:Vector2=pose.ankle-pose.knee
	var lateral:=Vector2(-limb.y,limb.x).normalized()
	var turn:float=pose.get("foot_angle115",0.0)
	for index in range(boot_vertices115.size()):
		var weights:Vector2=boot_vertices115[index]
		var offset:=limb*(weights.x-1.0)+lateral*weights.y
		points[index]=Vector2(pose.ankle)+offset.rotated(turn*boot_weights126[index])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),boot_indices115,points,PackedColorArray([tint]),boot_uv115,PackedInt32Array(),PackedFloat32Array(),ATLAS.get_rid())

func _draw_leg_ornament(pose: Dictionary, tint: Color) -> void:
	var pattern = int(fighter.stats.get("leg_decoration",0))
	if pattern==0:
		return
	var along: Vector2 = (pose.ankle-pose.knee).normalized()
	var across = Vector2(-along.y,along.x)
	var center: Vector2 = pose.knee+along*14.0
	var trim = Color("c5a366")*tint
	match pattern:
		1:
			for offset in [0.0,6.0]:
				draw_polyline(PackedVector2Array([center+along*offset-across*5,center+along*(offset+3),center+along*offset+across*5]),trim,1.5,false)
		2:
			draw_polyline(PackedVector2Array([center-along*5,center+across*4,center+along*5,center-across*4,center-along*5]),trim,1.5,false)
		3:
			draw_line(center-along*5,center+along*5,trim,2,false)
			draw_line(center-across*4,center+across*4,trim,2,false)
		4:
			for sign_value in [-1,1]:
				draw_line(center+along*5,center-along*4+across*4*sign_value,trim,1.5,false)

func _draw_rider_leg_patch(region: Rect2, source_a: Vector2, source_b: Vector2, a: Vector2, b: Vector2, thickness: float, tint: Color, cloth: bool = false) -> void:
	var points = PackedVector2Array()
	var uv = PackedVector2Array()
	var floor_frame=Transform2D.IDENTITY
	if cloth and cloth_floor117!=INF:floor_frame=Transform2D(get_parent().rotation,get_parent().position)*Transform2D(Vector2(int(fighter.direction),0),Vector2.DOWN,Vector2.ZERO)
	for corner in [region.position,Vector2(region.end.x,region.position.y),region.end,Vector2(region.position.x,region.end.y)]:
		var point=leg_patch_point113(corner,source_a,source_b,a,b,thickness)
		if cloth and cloth_floor117!=INF:
			point=cloth_contact117(point,floor_frame,cloth_floor117)
		points.append(point)
		uv.append(corner/ATLAS.get_size())
	if cloth and cloth_floor117!=INF:
		# Fixed triangles preserve the textured cloth when the free flap folds
		# against the floor; a flattened triangle must not reach triangulation.
		var indices=PackedInt32Array()
		for triangle in [Vector3i(0,1,2),Vector3i(0,2,3)]:
			if absf((points[triangle.y]-points[triangle.x]).cross(points[triangle.z]-points[triangle.x]))>.00001:indices.append_array(PackedInt32Array([triangle.x,triangle.y,triangle.z]))
		if not indices.is_empty():RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,PackedColorArray([tint]),uv,PackedInt32Array(),PackedFloat32Array(),ATLAS.get_rid())
		return
	draw_polygon(points,PackedColorArray([tint]),uv,ATLAS)

static func cloth_contact117(point: Vector2, frame: Transform2D, floor_y: float) -> Vector2:
	var depth=(frame*point).y-floor_y
	return point+frame.affine_inverse().basis_xform(Vector2.UP)*maxf(0.0,depth)

static func leg_patch_point113(point: Vector2, source_a: Vector2, source_b: Vector2, a: Vector2, b: Vector2, thickness: float) -> Vector2:
	return Rig115.leg_patch_point113(point,source_a,source_b,a,b,thickness)

static func boot_outline113(pose: Dictionary) -> PackedVector2Array:
	return Rig115.boot_outline113(pose)

static func arm_pose(value: Dictionary) -> Dictionary:
	if value.has("_body_pose115"):
		return value._body_pose115.pose
	var transform=Transform2D(Model.pose_angle(value)*int(value.direction),Model.rider_origin(value))
	return Rig115.arms(value,transform,Model.hand_position(value),Model.shield_grip(value),Model.shield_position(value))

static func shield_pose_transform(pose: Dictionary, value: Dictionary) -> Transform2D:
	return Rig115.shield_pose_transform(pose,value)

const DETACHED_NECK_LIMIT113 = .34

static func _head_hinge(pose: Dictionary, value: Dictionary) -> Transform2D:
	var hinge=Rig115.head_hinge(pose,value,float(Model.gait_pose(value).rider_pitch))
	hinge.origin+=_look_past_rim155(value)
	return hinge

# The rider looks past the inside edge. The jaw and the neck move
# together, with the collar pinned. Use actual guard travel, not input.
static func _look_past_rim155(value:Dictionary)->Vector2:
	var raised=smoothstep(.43,.70,float(value.get("guard",0.0)))
	var broad=smoothstep(.85,1.18,float(value.stats.get("shield_scale",1.0)))
	# Lean past the moving edge, then settle as the arm extends.
	var passing=1.0-smoothstep(.87,1.0,float(value.get("guard",0.0)))
	var corner=_kite_clearance157(value)
	return Vector2(-(7.5+3.0*passing+2.2*corner)*value.direction,-3.5-1.5*corner)*raised*broad

# The square top of a wide kite passes the visor before the elbow
# finishes opening. Lead with the inside rim and return at full guard.
static func _kite_clearance157(value:Dictionary)->float:
	if value.stats.get("shield_shape","kite")!="kite":return 0.0
	var high=float(value.get("guard",0.0))
	return smoothstep(.51,.73,high)*(1.0-smoothstep(.93,1.0,high))

static func head_transform(pose: Dictionary, value: Dictionary) -> Transform2D:
	var frame=Rig115.head_transform(pose,value,float(Model.gait_pose(value).rider_pitch))
	frame.origin+=pose.torso_transform.basis_xform(_look_past_rim155(value))
	return frame

static func neck_geometry(pose: Dictionary, value: Dictionary) -> Dictionary:
	# A short continuous bridge: jaw end follows the head, root stays buried
	# inside the reflected breastplate collar. Coordinates remain torso-local.
	var fit = HeadFit.layout(value.stats)
	var facing = int(value.direction)
	var base = Vector2(float(fit.collar.center[0])*facing,float(fit.collar.center[1])+2.0)
	var face: Rect2 = fit.face
	var top = Vector2((face.position.x+face.size.x*.515-3.0)*facing+float(fit.head_offset)*facing,face.position.y+face.size.y*.69)
	var neck_half = face.size.x*.14
	if not bool(fit.open):
		top = Vector2(float(fit.neck_x)*facing+float(fit.head_offset)*facing,-101)
		neck_half = 8.0
	top.y = minf(top.y,base.y-6.0)
	var hinge = _head_hinge(pose,value)
	return {"base":base,"top":hinge*top,"across":hinge.basis_xform(Vector2.RIGHT),
		"down":hinge.basis_xform(Vector2.DOWN),"half":neck_half,"collar_half":float(fit.collar.width)*.5,"open":bool(fit.open)}

func _draw_pose_neck(pose: Dictionary, fit: Dictionary, appearance: Dictionary, facing: int) -> void:
	if _head_hinge(pose,fighter).is_equal_approx(Transform2D.IDENTITY):
		HeadFit.draw_neck(self,fit,appearance,facing)
		return
	var neck = neck_geometry(pose,fighter)
	var top: Vector2 = neck.top
	var base: Vector2 = neck.base
	var across: Vector2 = neck.across
	var down: Vector2 = neck.down
	var half = float(neck.half)
	var width = float(neck.collar_half)
	var skin: Color = Face.SKIN[Face.Appearance.sanitize(appearance).skin]
	var material_color = skin.darkened(.17) if neck.open else Color("51595d")
	var shadow = skin.darkened(.39) if neck.open else Color("353d42")
	draw_colored_polygon(PackedVector2Array([top-across*(half+1)-down*3,top+across*(half+1)-down*3,base+Vector2(width-3,-4),base+Vector2(width,0),base+Vector2(-width,0),base+Vector2(-width+3,-4)]),Color("302a28"))
	draw_colored_polygon(PackedVector2Array([top-across*half-down*3,top+across*half-down*3,base+Vector2(width-4,-4),base+Vector2(width-2,-1),base+Vector2(-width+2,-1),base+Vector2(-width+4,-4)]),material_color)
	draw_colored_polygon(PackedVector2Array([top-across*half-down*2,top-across*(half-4)-down*2,base+Vector2(-width+6,-1),base+Vector2(-width+2,-1)]),shadow)
	draw_line(top-across*half-down,top+across*half-down,shadow,2)

static func _arm_in_space(arm: Dictionary, inverse: Transform2D) -> Dictionary:
	return {"shoulder":inverse*arm.shoulder,"elbow":inverse*arm.elbow,"hand":inverse*arm.hand}

func _draw_shoulder_seal(arm: Dictionary, tint: Color, near:bool) -> void:
	if not cloth_colors139.is_empty():
		Common.yoke(self,signf(arm.shoulder.x),arm,cloth_colors139,tint,near)
		return
	# The textured cap rotates with the humerus. Recess a small mail
	# gusset into the socket underneath it; never paint over the buckle.
	var s:Vector2=arm.shoulder
	draw_circle(s,12.0,Color("282732")*tint)
	draw_circle(s,10.0,Color("53515b")*tint)

# Local-space endpoints for the released rigid body and scene QA.
func held_lance145() -> Dictionary:
	var frame:Transform2D=detached_pose.torso_transform
	var inverse=frame.affine_inverse()
	var arm=_arm_in_space(detached_pose.right,inverse)
	_tailor_arm140("right",arm,inverse)
	return {"palm":frame*arm.palm140,"axis":frame.basis_xform(arm.shaft140).normalized(),"length":arm.weapon_length145,"stock":arm.pocket_depth148,"contact":arm.get("floor_lever145",0.0)}

# On the near breast the wrist grips the inboard strap. The simulated
# handle is in lane space, so do not simply translate the painted face.
const STRAP148=Vector2(-5,0)
static func guard_hand148(raw:Vector2,facing:float,plated:bool=true,lean:=0.0,reach:=1.0)->Vector2:
	# The left fist closes behind the boss. The shield's centre
	# stays beyond the sternum while the elbow is still at the ribs.
	var travel=clampf((raw.x*facing-38.0)*.075,-.6,1.5)
	# Carry a high guard out beyond the visor, pivoting at the elbow.
	# Start this reach only once the hand clears the shaft pocket.
	# At full recline the shoulder girdle winds back towards the saddle.
	var recline=smoothstep(.52,.98,-lean)
	var range_x=6.5-2.5*recline+18.0*smoothstep(91.0,104.0,-raw.y)
	var lift=smoothstep(56.0,89.0,-raw.y)
	var extension=range_x*reach*lift
	return Vector2(((5.0 if plated else 4.4)+travel+extension-3.0*recline)*facing,raw.y-3.0+5.0*lift)

static func guard_offset148(value:Dictionary)->Vector2:
	var pose=arm_pose(value)
	var torso:Transform2D=pose.torso_transform
	var raw=torso.affine_inverse()*Vector2(pose.left.hand)
	var plated=not Common.CLOTH.has(str(value.stats.get("armor_art","")))
	var shield=shield_pose_transform(pose,value)
	return torso*guard_hand148(raw,value.direction,plated,value.lean)-shield*(guard_turn155(value)*STRAP148)

# Reproject offsets from the boss, never the collision or damage.
static func rim_delta155(value:Dictionary,local:Vector2)->Vector2:
	return Model.shield_transform(value).basis_xform(guard_turn155(value)*local-local)

static func cue_delta155(value:Dictionary,point:Vector2)->Vector2:
	return rim_delta155(value,Model.shield_transform(value).affine_inverse()*point)

func loaded_offset148()->Vector2:
	# The aim controller can already point at another height on the
	# next frame. Unload from the struck line before tracking again.
	if strike_age148>=.32 or not fighter.acted or fighter.broken:return tip_offset148
	var roll=strike_roll148*smoothstep(.0,.13,strike_age148)
	var carry=strike_vector148.rotated(roll*float(fighter.direction))
	var current=Model.tip_position(fighter)-Model.hand_position(fighter)
	return (carry-current)*(1.0-smoothstep(.035,.32,strike_age148))

func follow_guard148(target:Dictionary,shift:Vector2)->void:
	guard_target148=Vector2.ZERO
	if guard_age148>=.56 or fighter.broken or not fighter.acted:return
	var slide=smoothstep(.0,.12,guard_age148)
	var release=smoothstep(.03,.16,guard_age148)
	var rise=slip148*slide*(1.0-smoothstep(.32,.56,guard_age148))
	if target.shield>0 and not target.get("unseated",false) and release<1.0:
		var entry=Model.shield_transform(target)*guard_local148+shift+rim_delta155(target,guard_local148)
		guard_target148=(entry-Model.tip_position(fighter))*(1.0-release)
	guard_target148.y+=rise

static func guard_turn155(value:Dictionary,support:=1.0)->Transform2D:
	var shield=Transform2D.IDENTITY
	# Turn the high shield edge toward the incoming lance around the
	# existing back strap. Only foreshorten in the camera projection.
	var lift=smoothstep(.46,.70,float(value.get("guard",0.0)))*support
	if lift>0.0:
		var wide=smoothstep(.86,1.18,float(value.stats.get("shield_scale",1.0)))
		# Angle the top edge away from the eye line during the lift.
		# As the elbow extends, settle into the narrower facing angle.
		var turn=1.0-smoothstep(.80,1.0,float(value.guard))
		shield.y-=shield.x*(.23+.16*wide+.28*wide*turn+.23*wide*_kite_clearance157(value))*lift
		shield.x*=1.0-(.18+.22*wide+.06*wide*turn)*lift
	return shield

func visible_shield148(pose:Dictionary,arm:Dictionary)->Transform2D:
	var shield=shield_pose_transform(pose,fighter)*guard_turn155(fighter,arm_support145)
	shield.origin=pose.torso_transform*arm.palm140-shield.basis_xform(STRAP148)
	return shield

# Pin the visible fingers to the shaft. A gloved palm is behind the front
# knuckles along the lance. This is separate from the vertical shield handle.
func _tailor_arm140(side:String,arm:Dictionary,frame:Transform2D) -> void:
	var facing=float(fighter.direction)
	var anchor:Vector2=arm.hand
	var tucked=1.0 if detached_pose.is_empty() else arm_support145
	# 3/4 camera: lead with the lance shoulder. The buckler belongs on
	# the other breast. Only the projection changes, never the hit sweep.
	var plated=not Common.CLOTH.has(str(fighter.stats.get("armor_art","")))
	var weapon=side=="right"
	var sign_x=facing if weapon else -facing
	var radius=(42.5 if plated else 40.5) if weapon else (35.0 if plated else 30.5)
	var recoil=clampf(impact_recoil,0,1.35)
	var brace=clampf(lance_recoil if weapon else shield_recoil,0,1.25)
	var effort=float(fighter.get("support152",0.0)) if weapon else 0.0
	if weapon and bool(fighter.get("physics115",false)):
		# Let the compressed stock drive the shoulder; retain only the
		# fast edge of the existing local vibration for the wood.
		brace=clampf(float(fighter.get("lance_compression",0.0))*.115+.14*brace,0.0,1.25)
	var root=Vector2(radius*sign_x,-65.0)
	var shoulder=root+Vector2(-facing*(brace*4.0+recoil*1.6),-brace*3.4+recoil*1.4-3.0*effort)*tucked
	# Keep the articulated free limbs on these same shoulders when
	# support fades. Mirror directions, not the whole rider or equipment.
	var raw_upper=(Vector2(arm.elbow)-Vector2(arm.shoulder))*Vector2(-1,1)
	var raw_lower=(anchor-Vector2(arm.elbow))*Vector2(-1,1)
	if tucked<1.0:
		# A rolled torso can make a forward reach project through the ribs.
		# Swing the elbow out into the visible half plane, then unfold.
		var swing=raw_upper.x*sign_x
		raw_upper.x=sign_x*maxf(swing,-radius*.35)
		var free_hand=shoulder+raw_upper+raw_lower
		raw_lower.x+=sign_x*maxf(0.0,11.0-free_hand.x*sign_x)
		# Reflection in the rotating chest flips gravity on the top arm.
		# Feed its downward component back as ground support takes over.
		if free_swing146<1.0 and is_instance_valid(get_parent()):
			var world=Transform2D(get_parent().rotation,Vector2.ZERO)*frame.affine_inverse()
			var down=world.affine_inverse().basis_xform(Vector2.DOWN)
			var load=(1.0-free_swing146)*smoothstep(.08,.90,-sign_x*down.x)
			# The upper arm rests on the ribs; the forearm can drape farther.
			raw_upper=resting_bone148(raw_upper,down,load,.38,sign_x)
			raw_lower=resting_bone148(raw_lower,down,load,.70,sign_x)
	arm.shoulder=shoulder
	if weapon and (detached_lance_visible or tucked>0.0):
		var angle=Model.lance_render_angle(fighter)
		var ray=frame.basis_xform(Vector2(cos(angle)*facing,sin(angle))).normalized()
		# A snapped lance starts on the line of the whole one, then eases to
		# its own short tip. Doing it at once moved the fist a palm's width.
		var held_line=(1.0-smoothstep(0.0,1.0,snap163)) if fighter.broken else 0.0
		var lost=held_line*Model.lance_render_length(fighter)*(Model.lance_input_length122(fighter)/Model.lance_length(fighter)-1.0)
		var tip=Vector2(arm.hand)+ray*(Model.lance_render_length(fighter)+lost)
		if not fighter.broken:
			tip+=frame.basis_xform(loaded_offset148())
		var pitch=(tip-shoulder-Vector2(0,18)).normalized().y
		var load=clampf(float(fighter.get("lance_compression",0)),0.0,14.0)
		var sweep=smoothstep(.06,.94,pitch)
		var lift=smoothstep(.10,.76,-pitch)
		# Roll the humerus around the ribs. On contact the stock drives
		# the elbow back first, then the shoulder and the bent forearm.
		# As the tip dips towards vertical, pull the elbow back so the
		# foreshortened forearm still supports a broken lance.
		var aft=-8.0+6.0*sweep+9.0*smoothstep(.42,.89,pitch)+17.0*smoothstep(.67,1.0,pitch)+load*.15+brace*3.6-9.0*lift-5.5*effort*tucked
		var upper=36.0+4.0*pitch-4.0*lift
		var bend=shoulder+Vector2(-aft*facing,sqrt(upper*upper-aft*aft))
		var pocket=shoulder.lerp(bend,Model.Load152.REST)
		var span=tip-pocket
		var line=span.normalized() if span.length_squared()>.000001 else ray
		var lead=minf(30.0+6.0*sweep-load*.16-1.7*brace,span.length()-Lance.GRIP_BACK144-6.0)
		if detached_lance_visible:
			arm.elbow=bend
			anchor=pocket+line*lead
			arm.weapon_length145=maxf(6.0,span.length()-lost-lead-Lance.GRIP_BACK144)
			if not detached_pose.is_empty() or bool(fighter.get("ko",false)):
				line=_grounded_axis145(frame,anchor,line,arm.weapon_length145,arm)
			arm.shaft140=line
			arm.weapon_base145=anchor+line*Lance.GRIP_BACK144
			# Carry the ferrule past the entire sleeve rather than
			# ending the stock halfway across the upper arm.
			arm.pocket_depth148=Lance.GRIP_BACK144+lead+19.0
		else:
			arm.elbow=shoulder+raw_upper.slerp(bend-shoulder,tucked)
			anchor=arm.elbow+raw_lower.slerp(pocket+line*lead-bend,tucked)
	elif not weapon and tucked>0.0:
		var grip=guard_hand148(anchor,facing,plated,fighter.lean,guard_reach149)
		# Shoulder and wrist determine the elbow on the hanging side of
		# the chain. Ease into full reach instead of snapping straight.
		var span=grip-shoulder
		var reach=span.length()
		var axis=span.normalized()
		var hanging=Vector2(-axis.y,axis.x)*facing
		var fold=sqrt(maxf(0.0,39.0*39.0-pow(minf(reach,74.0)*.5,2)))
		var joint=shoulder+span*.5+hanging*fold
		arm.elbow=joint.lerp(shoulder+raw_upper,1.0-tucked)
		anchor=grip.lerp(shoulder+raw_upper+raw_lower,1.0-tucked)
	else:
		arm.elbow=shoulder+raw_upper
		anchor=arm.elbow+raw_lower
	if tucked<1.0 and arm_clock163>=0.0:
		# Gravity, support and the released grip can each choose another
		# side of the elbow. Swing there at a limb's speed, never in a frame.
		var held:Dictionary=arm_trail163.get(side,{})
		if held.is_empty() or arm_clock163<float(held.age):
			held={"age":arm_clock163,"from":arm_clock163,"was":[arm.elbow,anchor],"now":[arm.elbow,anchor]}
		elif arm_clock163>float(held.age):
			held={"age":arm_clock163,"from":held.age,"was":held.now,"now":held.now}
		var travel=ARM_SPEED163*(arm_clock163-float(held.from))
		if travel>0.0:
			arm.elbow=Vector2(held.was[0]).move_toward(arm.elbow,travel*.55)
			anchor=Vector2(held.was[1]).move_toward(anchor,travel)
			held.now=[arm.elbow,anchor]
		arm_trail163[side]=held
	var middle=lerpf(11.0,-34.0,tucked)
	if tucked<1.0:
		# Neither relaxed arm may cross the breastbone under its own weight.
		arm.elbow.x=sign_x*maxf(arm.elbow.x*sign_x,middle)
		anchor.x=sign_x*maxf(anchor.x*sign_x,middle)
	if not detached_pose.is_empty() and cloth_floor117!=INF and is_instance_valid(get_parent()):
		# Account for the radius of the glove and sleeve. Ease into the
		# floor without lifting the entire falling rider by a drawn hand.
		var world=Transform2D(get_parent().rotation,get_parent().position)*frame.affine_inverse()
		var up=world.affine_inverse().basis_xform(Vector2.UP)
		# The drawn shoulder is wider than the solver's. Lying on it presses
		# it towards the chest instead of sinking the pauldron.
		arm.shoulder+=up*minf(12.0,_arm_contact146((world*Vector2(arm.shoulder)).y+(8.0 if plated else 3.0)))
		arm.elbow+=up*_arm_contact146((world*Vector2(arm.elbow)).y)
		anchor+=up*_arm_contact146((world*anchor).y)
		if not weapon and tucked<1.0:
			# The strapped rim follows the wrist as the rider rolls. Allow
			# the forearm to flex at the floor without moving the pelvis.
			var face=Transform2D(get_parent().rotation,Vector2.ZERO)*shield_pose_transform(detached_pose,fighter)
			var edge=-INF
			var outline=ShieldArt.remnant_polygon(fighter.stats) if fighter.shield<=0 else ShieldArt.Shield.polygon(fighter.stats.get("shield_shape","kite"),fighter.stats.get("shield_scale",1.0))
			for point in outline:
				edge=maxf(edge,face.basis_xform(point-STRAP148).y)
			var raise=maxf(0.0,(world*anchor).y+edge-cloth_floor117)
			# The rim may lift the wrist up to the breastbone, not past it.
			if up.x*sign_x<0.0:raise=minf(raise,maxf(0.0,(anchor.x*sign_x-middle)/(-up.x*sign_x)))
			anchor+=up*raise
	arm.palm140=anchor
	var back=(Vector2(arm.elbow)-anchor).normalized()
	# Run the bracer under the rim so a leather glove cannot read as
	# a fist hanging on the outside of a small shield.
	var palm_length=10.0 if weapon else lerpf(10.0,6.0,tucked)
	arm.wrist140=anchor+back*minf(palm_length,anchor.distance_to(arm.elbow)*.38)

static func resting_bone148(bone:Vector2,down:Vector2,load:float,slope:float,side:=0.0)->Vector2:
	if load<=0.0:return bone
	var axis=bone.normalized()
	var fall=axis.dot(down)
	if fall>=slope:return bone
	var tangent=Vector2(down.y,-down.x)
	# Prefer the arm's own side, so a relaxed hand does not settle by
	# sliding over the chest.
	if tangent.dot(axis)+.6*tangent.x*side<0.0:tangent=-tangent
	var supported=tangent*sqrt(1.0-slope*slope)+down*slope
	return bone.slerp(supported*bone.length(),load)

func _arm_contact146(y:float)->float:
	var depth=y+9.0-cloth_floor117
	if depth<=-3.0:return 0.0
	if depth>=3.0:return depth
	return (depth+3.0)*(depth+3.0)/12.0

func _grounded_axis145(inverse:Transform2D,palm:Vector2,axis:Vector2,length:float,arm:Dictionary)->Vector2:
	var world=inverse.affine_inverse()
	var floor_y=float(fighter.get("lane_y",0.0))+12.0
	if not detached_pose.is_empty():
		if not is_instance_valid(get_parent()):return axis
		world=Transform2D(get_parent().rotation,get_parent().position)*world
		floor_y=cloth_floor117
	var clearance=maxf(0.0,floor_y-(world*palm).y-7.0)
	var ray=world.basis_xform(axis).normalized()
	var lever=length+Lance.GRIP_BACK144 if ray.y>=0 else Lance.GRIP_BACK144-Lance.BUTT145
	if ray.y*lever<=clearance:return axis
	var y=clearance/lever
	# The end already touching the floor stays on its original side of
	# the hand as an unconscious rider pitches past vertical.
	var sign_x=float(fighter.direction) if lever>0 else signf(ray.x)
	if is_zero_approx(sign_x):sign_x=float(fighter.direction)
	arm.floor_lever145=lever
	var flat=Vector2(sign_x*sqrt(maxf(0.0,1-y*y)),y)
	return world.affine_inverse().basis_xform(flat).normalized()

func _draw_anatomical_arm(side: String, arm: Dictionary, tint: Color, upper: bool, lower: bool) -> void:
	var wrist:Vector2=arm.wrist140
	if not cloth_colors139.is_empty():
		var dir=float(fighter.direction)
		var first=(Vector2(arm.elbow)-Vector2(arm.shoulder)).normalized()
		var last=(wrist-Vector2(arm.elbow)).normalized()
		var flex=clampf((1.0-first.dot(last))*.64,0,1)
		if upper:
			Common.sleeve(self,arm.shoulder,arm.elbow,cloth_colors139,tint,false,cloth_id139,flex,dir)
			if side=="right":
				Common.sleeve_head149(self,arm,cloth_colors139,tint,dir)
			else:
				_draw_shoulder_seal(arm,tint,false)
		if lower:
			Common.sleeve(self,arm.elbow,wrist,cloth_colors139,tint,true,cloth_id139,flex,dir)
			Common.bend(self,arm,cloth_colors139,tint,dir,flex)
		return
	if upper:
		_draw_shoulder_seal(arm,tint,tint==Color.WHITE)
		# Underlap the atlas seams on both sides. The original crops have
		# transparent borders, particularly at a sharply bent elbow.
		draw_line(arm.shoulder,arm.elbow,Color("252331")*tint,19)
		ArmArt.draw_segment(self,side+"_upper",arm.shoulder,arm.elbow,34,tint,fighter.direction<0)
		ArmArt.shoulder147(self,arm,tint,str(fighter.stats.get("armor_art","")),side=="right",fighter.direction)
	if lower:
		draw_line(arm.elbow,wrist,Color("23212b")*tint,16)
		ArmArt.draw_segment(self,side+"_forearm",arm.elbow,wrist,23,tint,fighter.direction<0)
		ArmArt.elbow_guard145(self,arm,tint)

func _draw_grip(side: String, arm: Dictionary, tint: Color) -> void:
	var wrist:Vector2=arm.wrist140
	var palm:Vector2=arm.palm140
	if side=="right" and arm.has("shaft140"):
		ArmArt.closed_grip149(self,arm,tint,float(fighter.direction))
		return
	if wrist.distance_squared_to(palm)>.25:
		ArmArt.draw_segment(self,side+"_hand",wrist,palm,17,tint,fighter.direction<0)
		if side=="left" and cloth_colors139.is_empty():
			var axis=(palm-Vector2(arm.elbow)).normalized()
			var across=Vector2(-axis.y,axis.x)
			var cuff=wrist-axis*2.0
			draw_line(cuff-across*8,cuff+across*8,Color("282533")*tint,4)
			draw_line(cuff-across*7,cuff+across*7,Color("7a7f8a")*tint,1.6)
	if side=="right" and hand_open145>.01:
		ArmArt.relaxed_fingers145(self,arm,tint,float(fighter.direction),hand_open145)

static func arm_elbow(shoulder: Vector2, hand: Vector2, upper: float, lower: float) -> Vector2:
	return Rig115.arm_elbow(shoulder,hand,upper,lower)

static func lance_shoulder(facing: int) -> Vector2:
	return LANCE_SHOULDER*Vector2(facing,1)

static func shield_shoulder(facing: int) -> Vector2:
	return SHIELD_SHOULDER*Vector2(facing,1)

static func mirrored_transform(origin: Vector2, angle: float, facing: int) -> Transform2D:
	# Rotate in rider-local space, then reflect the complete pose. CanvasItem's
	# draw_set_transform scales the basis globally; also reversing its angle
	# reflected rotation twice, detaching the left-facing shield/shoulder.
	var mirror = Vector2(facing,1)
	return Transform2D(Vector2.RIGHT.rotated(angle)*mirror,Vector2.DOWN.rotated(angle)*mirror,origin*mirror)

func _draw_lance(hand: Vector2, angle: float, length: float, broken: bool, layer: int = Lance.Layer.WHOLE, pocket_depth:float=Lance.BUTT145) -> void:
	Lance.draw(self,fighter.stats,hand,angle,length,broken,lance_recoil,mode,layer,clock,pocket_depth)

func _lance_surface_point(hand: Vector2, angle: float, length: float, broken: bool, distance: float) -> Vector2:
	return Lance.surface(hand,angle,distance,0,length,broken,lance_recoil)

func _draw_heraldry(center: Vector2, design: String) -> void:
	if design == "cross":
		draw_line(center+shield_projection(Vector2(-13,0)),center+shield_projection(Vector2(13,0)),Color("315c7e"),5)
		draw_line(center+shield_projection(Vector2(0,-23)),center+shield_projection(Vector2(0,22)),Color("315c7e"),4)
	elif design == "diamond":
		draw_colored_polygon(PackedVector2Array([center+shield_projection(Vector2(0,-18)),center+shield_projection(Vector2(12,0)),center+shield_projection(Vector2(0,18)),center+shield_projection(Vector2(-12,0))]),Color("332d23"))
	elif design == "chevron":
		draw_polyline(PackedVector2Array([center+shield_projection(Vector2(-16,10)),center+shield_projection(Vector2(0,-9)),center+shield_projection(Vector2(16,10))]),Color("eadfc1"),5)
	else:
		var direction = int(fighter.direction)
		draw_line(center+shield_projection(Vector2(-15*direction,-20)),center+shield_projection(Vector2(15*direction,20)),Color("e9d6a2"),6)

func _draw_shield(center: Vector2, design: String) -> void:
	if float(fighter.shield)<=0:
		ShieldArt.draw_broken(self,fighter.stats,center)
		return
	var ratio = float(fighter.shield)/float(fighter.stats.get("shield_capacity",78.0))
	var tint = Color.WHITE.darkened(.18 if ratio<.32 else 0).lerp(Color(1.5,1.5,1.25),maxf(0,shield_recoil)*.55)
	# A compressed, slanted face plus a visible wooden rear rim makes the
	# shield brace toward the opponent instead of reading as a screen decal.
	var base_outline = Shield.outline(str(fighter.stats.get("shield_shape","kite")))
	var back = PackedVector2Array()
	var thickness = 9.0 if str(fighter.stats.get("shield_class",""))=="heavy" else 3.5
	for point in base_outline:
		back.append(center+shield_projection(point*float(fighter.stats.get("shield_scale",1.0)))+Vector2(-thickness,3))
	draw_colored_polygon(back,Color("30251e"))
	var back_rim = back.duplicate()
	back_rim.append(back[0])
	draw_polyline(back_rim,Color("8a6240"),3)
	if fighter.stats.has("shield_shape"):
		# Shared with the armoury icon. The shield's own device is independent
		# from the family arms on the surcoat, horse cloth and lance pennon.
		ShieldArt.draw(self,fighter.stats,center,true,tint,shield_recoil,1.0,int(fighter.direction),ratio)
		return
	else:
		var face = PackedVector2Array()
		var uv = PackedVector2Array()
		for point in base_outline:
			face.append(center+shield_projection(point))
			uv.append((point+Vector2(40,52))/Vector2(80,104))
		draw_colored_polygon(face,Color("a64132" if red else "27568a")*tint)
		draw_polygon(face,PackedColorArray([tint]),uv,shield_texture)
		face.append(face[0])
		draw_polyline(face,Color("c5a568")*tint,3)
	_draw_heraldry(center+Vector2(-2.5,0)*shield_recoil,design)
	if ratio<.54:
		draw_polyline(PackedVector2Array([center+Vector2(-5,-27),center+Vector2(3,-9),center+Vector2(-4,7),center+Vector2(4,24)]),Color("302d28"),2,true)

static func shield_projection(point: Vector2) -> Vector2:
	return Shield.project(point)

static func torso_surface115(point: Vector2, pose: Dictionary) -> Vector2:
	var lower: Transform2D = pose.get("pelvis_deform",Transform2D.IDENTITY)
	return point.lerp(lower*point,smoothstep(-45.0,-8.0,point.y))

func _torso_surface_point(point: Vector2) -> Vector2:
	# Reflect source armour/UV coordinates once. Solved body and hit-marker
	# points already have their facing and must not pass through this mapping.
	if not cloth_colors139.is_empty():point+=_dress_point140(point)
	point.x*=int(fighter.direction)
	# Shared Model reaction now carries the rider/head/arms and colliders.
	# Only a restrained cloth/plate flex remains; a bending chest bitmap is
	# no longer the entire impact response or a substitute for moving joints.
	var t = clampf((point.y+94.0)/104.0,0,1)
	var deformed = point.lerp(torso_deform115*point,smoothstep(-45.0,-8.0,point.y))
	deformed+=Vector2(-int(fighter.direction)*1.5*clampf(impact_recoil,-1,1)*sin(PI*t),0)
	# Loose cloth extends past the narrow sitting-bone collider. Fold its
	# lower rows at the floor without lifting any rigid body or boot. The
	# original texture/UVs remain intact; cloth supplies no support force.
	if cloth_floor117!=INF and point.y>=-28.0:
		var depth=(cloth_torso_frame117*deformed).y-cloth_floor117
		if depth>0.0:deformed+=cloth_up117*depth
	return deformed

var torso_sources116=PackedVector2Array()
var torso_uv116=PackedVector2Array()
var torso_indices116=PackedInt32Array()
var torso_vertices116=PackedVector2Array()
var torso_cloth140=false

func _surface_grid140(cloth:bool) -> void:
	torso_cloth140=cloth
	torso_sources116.clear()
	torso_indices116.clear()
	torso_uv116.clear()
	# Anchor the centre of the collar independently from raised sleeves.
	# Add an exact belt row so a billowing skirt cannot drag the belt.
	var columns=[0.0,.5,1.0] if cloth else [0.0,1.0]
	var rows=[0.0,10.0,22.0,38.0,52.0,66.0,82.0,104.0] if cloth else [0.0,104.0/6,104.0/3,52.0,208.0/3,520.0/6,104.0]
	var w=columns.size()
	for row in rows.size():
		for column in w:
			var uv=Vector2(columns[column],rows[row]/104.0)
			torso_uv116.append(uv)
			torso_sources116.append(Vector2(-47,-94)+uv*Vector2(94,104))
			if column+1<w and row+1<rows.size():
				var a=row*w+column
				torso_indices116.append_array(PackedInt32Array([a,a+1,a+w+1,a,a+w+1,a+w]))
	torso_vertices116.resize(torso_sources116.size())

func _draw_impact_torso() -> void:
	var cloth=not cloth_colors139.is_empty()
	if torso_sources116.is_empty() or torso_cloth140!=cloth:_surface_grid140(cloth)
	for i in torso_sources116.size():torso_vertices116[i]=_torso_surface_point(torso_sources116[i])
	# Preserve the former tiny-triangle rejection at extreme bends.
	var used=PackedInt32Array()
	for triangle in range(torso_indices116.size()/3):
		var a=torso_indices116[triangle*3];var b=torso_indices116[triangle*3+1];var c=torso_indices116[triangle*3+2]
		if absf((torso_vertices116[b]-torso_vertices116[a]).cross(torso_vertices116[c]-torso_vertices116[a]))>=.00001:used.append_array(PackedInt32Array([a,b,c]))
	if not used.is_empty():RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),used,torso_vertices116,PackedColorArray([Color.WHITE]),torso_uv116,PackedInt32Array(),PackedFloat32Array(),torso_texture.get_rid())

func _draw_armor_detail() -> void:
	if torso_has_authored_detail:
		# New plates/mail have their own structure; do not paint the old shared
		# coloured bib over every breastplate.
		return
	if not fighter.stats.has("armor_color"):
		return
	var color = Color(str(fighter.stats.armor_color))
	var quality = int(fighter.stats.get("armor_quality",0))
	var cloth = PackedVector2Array()
	for point in [Vector2(-25,-65),Vector2(16,-64),Vector2(25,-22),Vector2(-22,-19)]:
		cloth.append(_torso_surface_point(point))
	draw_colored_polygon(cloth,color.darkened(.15))
	draw_line(_torso_detail_point122(Vector2(-21,-61)),_torso_detail_point122(Vector2(-18,-23)),color.lightened(.25),3)
	if quality>=1:
		draw_line(_torso_detail_point122(Vector2(-20,-24)),_torso_detail_point122(Vector2(20,-26)),Color("c4ad70"),3)
	if quality>=2:
		for i in range(quality+1):
			draw_rect(Rect2(_torso_detail_point122(Vector2(-17+i*6,-61)),Vector2(2*int(fighter.direction),2)).abs(),Color("d2c5a2"))
	if quality>=3:
		draw_polyline(PackedVector2Array([_torso_detail_point122(Vector2(-17,-53)),_torso_detail_point122(Vector2(0,-40)),_torso_detail_point122(Vector2(14,-54))]),Color("d1ba7e"),3)
	if quality==5:
		for x in [-14,0,14]:
			draw_line(_torso_detail_point122(Vector2(x,-36)),_torso_detail_point122(Vector2(x+3,-30)),Color("ecddaa"),2)

func _torso_detail_point122(point: Vector2) -> Vector2:
	return point*Vector2(int(fighter.direction),1)
