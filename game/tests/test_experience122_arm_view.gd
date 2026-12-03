extends SceneTree
## Isolated rendered geometry/reaction fixtures, not natural matches or videos.
## Only root schedules this driver through run_phys115 -Budget gpu.
const Model = preload("res://scripts/core/joust_match.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
const Fallen = preload("res://scripts/visual/fallen_rider.gd")
const Body = preload("res://scripts/visual/rider_body114.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const DT = 1.0 / 120.0
const VIEW_SIZE = Vector2i(620,620)
const VIEW_SCALE = 1.13
const CANDIDATES = "E:/GALUMU/docs/development/logs/experience122-mirror-candidates/manifest.json"
var manifest_path = CANDIDATES
var folder = ""
var group = "poses"
var kit = "light"
var solver_path = ""
var model_script: Script = Model
var rider_script: Script = Rider
var fallen_script: Script = Fallen
var solver_label = "A_production"
var provenance: Dictionary = {}
var failures: Array[String] = []
var records: Array = []
var captures: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if not ok and why not in failures:
		failures.append(why)

func verify_solver() -> void:
	if solver_path.is_empty():
		return
	check(manifest_path==manifest_path.simplify_path() and manifest_path.begins_with("E:/GALUMU/docs/development/logs/experience122-"),"Candidate manifest outside task scope")
	if not failures.is_empty():return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	check(manifest is Dictionary,"Candidate manifest missing or invalid")
	if not manifest is Dictionary:
		return
	provenance.manifest_path = manifest_path
	provenance.manifest_sha256 = FileAccess.get_sha256(manifest_path)
	provenance.sources = {}
	provenance.candidate_files = {}
	for path in manifest.sources:
		var actual = FileAccess.get_sha256("E:/GALUMU/"+str(path)).to_lower()
		provenance.sources[path] = actual
		check(actual==str(manifest.sources[path]).to_lower(),"Candidate baseline changed: "+str(path))
	var chosen: Dictionary = {}
	for label in manifest.candidates:
		var candidate: Dictionary = manifest.candidates[label]
		if str(candidate.model_path)==solver_path:
			chosen = candidate
			solver_label = str(label)
	check(not chosen.is_empty(),"Solver is not a registered candidate")
	if chosen.is_empty():
		return
	for key in chosen.files:
		var item: Dictionary = chosen.files[key]
		check(str(item.path)==str(item.path).simplify_path() and str(item.path).begins_with("E:/GALUMU/docs/development/logs/experience122-"),"Candidate dependency outside task scope")
		var actual = FileAccess.get_sha256(str(item.path)).to_lower()
		provenance.candidate_files[item.path] = actual
		check(actual==str(item.sha256).to_lower(),"Candidate file changed: "+str(item.path))
	check(provenance.candidate_files.has(solver_path),"Model source absent from candidate file registry")
	for key in ["rider_view_path","fallen_view_path"]:
		if chosen.has(key):check(provenance.candidate_files.has(str(chosen[key])),"Renderer absent from candidate file registry: "+key)
	if failures.is_empty():
		model_script = load(solver_path) as Script
		check(model_script!=null,"Could not load candidate Model")
		if chosen.has("rider_view_path"):rider_script=load(str(chosen.rider_view_path)) as Script
		if chosen.has("fallen_view_path"):fallen_script=load(str(chosen.fallen_view_path)) as Script
		check(rider_script!=null and fallen_script!=null,"Could not load registered candidate renderer")
		provenance.renderers={"rider":rider_script.resource_path,"fallen":fallen_script.resource_path}

func equipment() -> Dictionary:
	return {"armor":"de_armor_5" if kit=="heavy" else "de_armor_0",
		"helmet":"de_helmet_5" if kit=="heavy" else "de_helmet_0",
		"horse":"horse_bay","lance":"lance_ash","shield":"shield_basic","crest":"crest_bend"}

func make_scene(parent: Node, index: int, settings: Dictionary, stats: Dictionary) -> Dictionary:
	var facing = 1 if index==0 else -1
	var viewport = SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	var picture = TextureRect.new()
	picture.texture = viewport.get_texture()
	picture.position = Vector2(index*VIEW_SIZE.x,42)
	picture.size = VIEW_SIZE
	parent.add_child(picture)
	var label = Label.new()
	label.text = "%s | facing %+d | %s" % [settings.id,facing,kit]
	label.position = Vector2(index*VIEW_SIZE.x+12,12)
	parent.add_child(label)
	var world = Node2D.new()
	world.scale = Vector2.ONE*VIEW_SCALE
	viewport.add_child(world)
	var line = Line2D.new()
	line.points = PackedVector2Array([Vector2(-20000,12+32*facing),Vector2(20000,12+32*facing)])
	line.width = 2.0
	line.default_color = Color("a99664")
	world.add_child(line)
	var model: JoustMatch = model_script.new("war",stats,stats,122000)
	var f: Dictionary = model.fighters[0]
	f.x = 0.0
	f.direction = facing
	f.lane_y = 32.0*facing
	f.speed = 380.0
	f.gait_moving = true
	f.gait_phase = 0.0
	f.guard = .43
	f.guard_target = .43
	model._ensure_body115(0)
	var rider = rider_script.new()
	rider.fighter = f
	rider.moving = true
	rider.mode = "war"
	world.add_child(rider)
	rider.set_process(false)
	return {"model":model,"f":f,"rider":rider,"world":world,"fall":null,"settings":settings,
		"detach_tick":-1,"transfer":{},"authored_hit":{},"samples":[]}

func active_body(scene: Dictionary):
	return scene.model.bodies115[0].body if scene.fall==null else scene.fall.body

func json_safe(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x,value.y]
	if value is Transform2D:
		return {"x":json_safe(value.x),"y":json_safe(value.y),"origin":json_safe(value.origin)}
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value:
			result[str(key)] = json_safe(value[key])
		return result
	if value is Array or value is PackedVector2Array:
		var result: Array = []
		for item in value:
			result.append(json_safe(item))
		return result
	return value

func record_sample(scene: Dictionary, tick: int) -> Dictionary:
	var f: Dictionary = scene.f
	var body = active_body(scene)
	var actual: Dictionary = rider_script.arm_pose(f) if scene.fall==null else scene.fall.visual.detached_pose
	# Detached poses are local render coordinates; report physical world anchors
	# separately so they cannot be mistaken for a sudden position discontinuity.
	var joints: Dictionary = {}
	for side in ["left","right"]:
		var elbow = Body.ELBOW_L if side=="left" else Body.ELBOW_R
		var hand = Body.HAND_L if side=="left" else Body.HAND_R
		joints[side] = {"shoulder":body.anchor("shoulder_l" if side=="left" else "shoulder_r"),
			"elbow":body.p[elbow],"hand":body.p[hand]}
	var snapshot = {"tick":tick,"simulation_seconds":tick*DT,"unseated":bool(f.get("unseated",false)),
		"aim":f.aim,"guard":f.guard,"lean":f.lean,"arm":f.arm,"seat_support":f.get("seat_support",1.0),
		"body_world":body.x,"pelvis_world":body.pelvis_x,"physical_arms_world":joints,
		"render_pose":actual,"render_coordinates":"world" if scene.fall==null else "FallenRider local",
		"settled":bool(scene.fall.settled) if scene.fall!=null else false}
	scene.samples.append(json_safe(snapshot))
	return snapshot

func apply_authored_hit(scene: Dictionary) -> void:
	var f: Dictionary = scene.f
	var body = scene.model.bodies115[0].body
	var zone = str(scene.settings.zone)
	var point: Vector2 = body.p[Body.HAND_R] if zone=="lance" else body.p[Body.HAND_L] if zone=="shield" else body.x
	if zone=="shield":
		point = Model.shield_position(f)
	var event = {"zone":zone,"position":point,"direction":-int(f.direction),
		"impulse":float(scene.settings.impulse),"ko_reason":"impact"}
	scene.authored_hit = json_safe(event)
	# This uses the real finite delivery/force chain. It does not call the
	# damage/contact resolver and must not be counted as a natural lance hit.
	scene.model.bodies115[0].queue_hit(event)

func transfer_if_detached(scene: Dictionary, tick: int) -> void:
	var mounted = scene.model.bodies115[0]
	if not mounted.detached or scene.fall!=null:
		return
	var body = mounted.body
	var before_points: PackedVector2Array = body.p.duplicate()
	var before_velocities: PackedVector2Array = body.vel.duplicate()
	var before = {"x":body.x,"v":body.v,"pelvis_x":body.pelvis_x,"pelvis_v":body.pelvis_v,
		"theta":body.theta,"pelvis_theta":body.pelvis_theta}
	var payload: Dictionary = scene.model.take_body115(0)
	var event = {"zone":scene.settings.get("zone","seat"),"direction":-int(scene.f.direction),
		"impulse":scene.settings.get("impulse",0.0),"ko_reason":"impact" if not scene.authored_hit.is_empty() else "seat"}
	var actor = fallen_script.new()
	scene.world.add_child(actor)
	actor.setup(scene.f,event,scene.rider,payload)
	actor.set_process(false)
	actor.visual.set_process(false)
	actor.far_leg.set_process(false)
	scene.fall = actor
	scene.detach_tick = tick
	var unchanged = actor.body==body and body.p==before_points and body.vel==before_velocities
	for key in before:
		unchanged = unchanged and body.get(key)==before[key]
	scene.transfer = {"same_body":actor.body==body,"positions_velocities_unchanged":unchanged,"tick":tick}
	check(unchanged,"Transfer changed physical body state: %s facing%d" % [scene.settings.id,scene.f.direction])
	# Full backward lean may genuinely lose support. Record it as pre-impact
	# coverage instead of forcing the rider back into the saddle or calling
	# every such outcome a defect. The reviewer judges the actual trajectory.

func advance_scene(scene: Dictionary, tick: int) -> void:
	var f: Dictionary = scene.f
	if scene.fall==null:
		var target_height = -float(f.lane_y)+float(scene.settings.height)
		var aim = Model.aim_for_height122(f,target_height)
		scene.model.set_controls(0,aim,float(scene.settings.lean),false,DT,float(scene.settings.guard))
		Model.advance_reaction(f,DT)
		Model.advance_unsteady(f,DT,true)
		Model.release_drive_pose(f,DT)
		if tick==241 and scene.settings.has("zone"):
			apply_authored_hit(scene)
	f.x += float(f.speed)*int(f.direction)*DT
	f.gait_phase += DT*TAU*Model.Gait.frequency(float(f.speed))
	if scene.fall==null:
		scene.model._advance_body115(0,DT)
		transfer_if_detached(scene,tick)
	else:
		scene.fall.advance(DT)
	var body = active_body(scene)
	check(body.x.is_finite() and body.pelvis_x.is_finite(),"Nonfinite body in "+str(scene.settings.id))
	for point in body.p:
		check(Vector2(point).is_finite(),"Nonfinite limb in "+str(scene.settings.id))
	scene.rider.position = Vector2(float(f.x),float(f.lane_y))
	scene.rider._process(DT)
	var centre = float(f.x) if scene.fall==null else float(scene.fall.position.x)
	scene.world.position = Vector2(310.0-centre*VIEW_SCALE,550.0-float(f.lane_y)*VIEW_SCALE)

func capture(settings: Dictionary, tick: int, scenes: Array) -> void:
	for scene in scenes:
		record_sample(scene,tick)
	await process_frame
	await RenderingServer.frame_post_draw
	var name = "%s_t%04d.png" % [settings.id,tick]
	var image = root.get_texture().get_image()
	check(image!=null and image.get_size()==Vector2i(1240,662),"Unexpected framebuffer size")
	if image==null:
		return
	var result = image.save_png(folder.path_join(name))
	check(result==OK,"Could not save "+name)
	captures.append({"file":name,"tick":tick,"simulation_seconds":tick*DT,
		"sha256":FileAccess.get_sha256(folder.path_join(name)),"size":[image.get_width(),image.get_height()]})

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--group="):group=arg.trim_prefix("--group=")
		if arg.begins_with("--kit="):kit=arg.trim_prefix("--kit=")
		if arg.begins_with("--solver="):solver_path=arg.trim_prefix("--solver=")
		if arg.begins_with("--input="):manifest_path=arg.trim_prefix("--input=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		push_error("Arm view requires a new folder, protected test profile and isolated GPU wrapper")
		quit(2)
		return
	if group not in ["poses","reactions"] or kit not in ["light","heavy"]:
		push_error("Arm view group must be poses/reactions and kit light/heavy")
		quit(2)
		return
	var state = root.get_node_or_null("GameState")
	if state==null or not str(state.save_path).contains("qa_"):
		push_error("Arm view requires an isolated QA save path")
		quit(2)
		return
	verify_solver()
	if not failures.is_empty():
		print(failures)
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(2)
		return
	root.size = Vector2i(1240,662)
	root.content_scale_size = root.size
	RenderingServer.set_default_clear_color(Color("21382f"))
	var items = Catalogue.load_items()
	var equipped = equipment()
	for id in equipped.values():
		check(not Catalogue.find(items,id).is_empty(),"Unknown equipment "+str(id))
	var stats: Dictionary = Catalogue.stats(items,equipped)
	var fixtures: Array = []
	if group=="poses":
		for guard in [0.0,.43,1.0]:
			for lean in [-1.0,1.0]:
				fixtures.append({"id":"pose_g%02d_l%+d" % [roundi(guard*100),int(lean)],
					"guard":guard,"lean":lean,"height":-279.0 if lean<0.0 else -178.0})
	else:
		for hit in [["lance",35.0],["shield",55.0],["body",85.0]]:
			fixtures.append({"id":"reaction_"+str(hit[0]),"guard":.43,"lean":.25,"height":-279.0,"zone":hit[0],"impulse":hit[1]})
	for settings in fixtures:
		var stage = Node.new()
		root.add_child(stage)
		var scenes: Array = [make_scene(stage,0,settings,stats),make_scene(stage,1,settings,stats)]
		var final_tick = 240 if group=="poses" else 960
		var capture_ticks = [60,240] if group=="poses" else [240,245,259,301,480,960]
		for tick in range(1,final_tick+1):
			var newly_detached = false
			for scene in scenes:
				advance_scene(scene,tick)
				newly_detached = newly_detached or int(scene.detach_tick)==tick
			if tick in capture_ticks or newly_detached:
				await capture(settings,tick,scenes)
			elif tick%24==0:
				await process_frame
		for scene in scenes:
			records.append({"fixture":settings,"facing":scene.f.direction,"lane_y":scene.f.lane_y,
				"detach_tick":scene.detach_tick,"transfer":scene.transfer,"authored_hit":scene.authored_hit,
				"samples":scene.samples,"settled":bool(scene.fall.settled) if scene.fall!=null else false})
		stage.queue_free()
		await process_frame
		await process_frame
	var detached_count = 0
	var preimpact_detached_count = 0
	for row in records:
		if int(row.detach_tick)>=0:
			if row.authored_hit.is_empty():preimpact_detached_count+=1
			else:detached_count+=1
	var report = {"passed":failures.is_empty(),"failures":failures,"solver":solver_label,"solver_path":solver_path,
		"provenance":provenance,"group":group,"kit":kit,"equipment":equipped,"stats":stats,
		"cases":records,"captures":captures,"natural_detach_after_authored_impulse_count":detached_count,
		"preimpact_detach_count":preimpact_detached_count,
		"scope":"Two actual RiderView renderers at a time; finite production controls and actual candidate physical snapshots. Equal scripted380px/s and gait phase, actual opposite32px lanes. Sparse rendered fixtures, not natural matches, normal-speed videos, OS input, human play or FPS evidence.",
		"coverage_limits":"Pose target angles and forces are authored. Hits are queued through the real finite force chain, not contact/damage resolution. No forced detachment or terminal pose; absence of detachment leaves transfer coverage incomplete. A passing report only establishes finite state, unchanged handoff and written GPU captures; a reviewer must inspect their anatomy/occlusion.",
		"normal_speed_human_review":"not_executed","audio":"Dummy; no listening claim"}
	var file = FileAccess.open(folder.path_join("report.json"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string(JSON.stringify(json_safe(report),"\t"))
	file.close()
	print("EXPERIENCE122_ARM_VIEW ",failures)
	quit(0 if failures.is_empty() else 1)
