extends SceneTree
## Render exact recorded natural rider snapshots; no match or Body.step here.
const Rider122=preload("res://scripts/visual/rider_view.gd")
const SIZE122=Vector2i(620,620)
const SCALE122=1.13
var input122=""
var folder122=""
var failures122:Array=[]
var rendered122:Array=[]
var provenance122:Dictionary={}

func _initialize()->void:call_deferred("run")

func check122(condition:bool,message:String)->void:
	if not condition and message not in failures122:failures122.append(message)

func value_only122(value:Variant,depth:int=0)->bool:
	if depth>40:return false
	if typeof(value) in [TYPE_OBJECT,TYPE_CALLABLE,TYPE_SIGNAL,TYPE_RID]:return false
	if value is Dictionary:
		if value.size()>4096:return false
		for key in value:
			if not value_only122(key,depth+1) or not value_only122(value[key],depth+1):return false
	elif value is Array:
		if value.size()>4096:return false
		for item in value:
			if not value_only122(item,depth+1):return false
	return true

func identity_equal122(actual: Dictionary, expected: Dictionary) -> bool:
	# Binary captures retain ints; JSON parses numeric metadata as floats.
	# Compare the fixed identity schema by value, never coerce strings/bools.
	if actual.size()!=7 or expected.size()!=7:return false
	for key in ["row","seed","side"]:
		if typeof(actual.get(key)) not in [TYPE_INT,TYPE_FLOAT] or typeof(expected.get(key)) not in [TYPE_INT,TYPE_FLOAT]:return false
		var a=float(actual[key]);var b=float(expected[key])
		if not is_finite(a) or not is_finite(b) or a!=floor(a) or b!=floor(b) or a!=b:return false
	for key in ["configuration","policy","target"]:
		if not actual.get(key) is String or not expected.get(key) is String or actual[key]!=expected[key]:return false
	return actual.get("phase_swapped") is bool and expected.get("phase_swapped") is bool and actual.phase_swapped==expected.phase_swapped

func normalized122(path:String)->String:
	return path.replace("\\","/").simplify_path()

func safe_source122(path:String)->bool:
	return normalized122(path).begins_with("E:/GALUMU/docs/development/logs/phys115-experience122-") and FileAccess.file_exists(path)

func make_picture122(stage:Node,index:int,payload:Dictionary)->Dictionary:
	var fighter:Dictionary=payload.fighters[index].duplicate(true)
	var position=Vector2(float(fighter.x),float(fighter.get("lane_y",0.0)))
	var viewport=SubViewport.new()
	viewport.size=SIZE122;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.add_child(viewport)
	var picture=TextureRect.new()
	picture.position=Vector2(index*SIZE122.x,42);picture.size=SIZE122
	picture.texture=viewport.get_texture();stage.add_child(picture)
	var label=Label.new()
	label.text="t=%.3fs | side%d facing%+d | %s" % [float(payload.time),index,int(fighter.direction),"after hit" if bool(payload.had_natural_hit) else "before first hit"]
	label.position=Vector2(index*SIZE122.x+12,10)
	label.add_theme_font_size_override("font_size",18);stage.add_child(label)
	var world=Node2D.new()
	world.scale=Vector2.ONE*SCALE122
	world.position=Vector2(310.0-position.x*SCALE122,550.0-position.y*SCALE122)
	viewport.add_child(world)
	var floor=Line2D.new()
	floor.points=PackedVector2Array([Vector2(position.x-400.0,position.y+12.0),Vector2(position.x+400.0,position.y+12.0)])
	floor.width=2;floor.default_color=Color("a99664");world.add_child(floor)
	var rider=Rider122.new()
	rider.fighter=fighter;rider.mode="war";rider.red=index==1
	rider.position=position;rider.moving=bool(fighter.get("gait_moving",false))
	rider.clock=float(fighter.get("pose_clock113",payload.time))
	world.add_child(rider);rider.set_process(false)
	var body_bytes=var_to_bytes(fighter._body_pose115)
	# Initialize original presentation at zero elapsed time. No game model,
	# body solve or guessed rider pose exists in this renderer.
	rider._process(0.0)
	return {"rider":rider,"fighter":fighter,"body_bytes":body_bytes,"viewport":viewport}

func render122(entry:Dictionary,payload:Dictionary)->void:
	var stage=Node.new();root.add_child(stage)
	var scenes=[make_picture122(stage,0,payload),make_picture122(stage,1,payload)]
	await process_frame
	await RenderingServer.frame_post_draw
	var nonblank:Array=[]
	for scene in scenes:
		check122(var_to_bytes(scene.fighter._body_pose115)==scene.body_bytes,"Renderer changed recorded rider body")
		var image:Image=scene.viewport.get_texture().get_image()
		var colors:Dictionary={}
		if image!=null:
			for y in range(20,SIZE122.y-20,8):
				for x in range(20,SIZE122.x-20,8):colors[image.get_pixel(x,y).to_rgba32()]=true
		check122(image!=null and image.get_size()==SIZE122 and colors.size()>24,"Recorded rider viewport is blank or incomplete")
		nonblank.append(colors.size())
	var image:Image=root.get_texture().get_image()
	var filename="natural_%02d_t%04d.png" % [int(entry.index),roundi(float(payload.time)*1000.0)]
	check122(image!=null and image.get_size()==Vector2i(1240,662),"Unexpected natural snapshot viewport size")
	if image!=null:
		check122(image.save_png(folder122.path_join(filename))==OK,"Could not save natural snapshot")
		rendered122.append({"file":filename,"sha256":FileAccess.get_sha256(folder122.path_join(filename)),
			"capture_file":entry.file,"capture_sha256":entry.sha256,"time":payload.time,
			"had_natural_hit":payload.had_natural_hit,"identity":payload.identity,"sampled_colors":nonblank})
	stage.queue_free()
	await process_frame
	await process_frame

func run()->void:
	var seen:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["input","folder"]:
			if argument.begins_with("--"+key+"="):
				if seen.has(key):push_error("NATURAL_RENDER122 duplicate argument");quit(2);return
				seen[key]=argument.trim_prefix("--"+key+"=")
	input122=str(seen.get("input",""));folder122=str(seen.get("folder",""))
	var state=root.get_node_or_null("GameState")
	if not safe_source122(input122) or folder122.is_empty() or DirAccess.dir_exists_absolute(folder122) or DisplayServer.get_name()=="headless" or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or state==null or not str(state.save_path).contains("qa_"):
		push_error("NATURAL_RENDER122 requires protected isolated GPU, actual input report and a new output folder");quit(2);return
	var report:Variant=JSON.parse_string(FileAccess.get_file_as_string(input122))
	if not report is Dictionary or not bool(report.get("complete",false)) or not bool(report.get("passed",false)):
		push_error("NATURAL_RENDER122 input run is not complete/passed");quit(2);return
	var capture:Dictionary=report.get("natural_captures122",{})
	check122(capture.get("objects_allowed",true)==false,"Input did not prohibit object serialization")
	check122(capture.get("captures",[]).size()==10 and int(capture.get("expected_count",0))==10,"Input does not contain ten expected natural captures")
	for source in capture.get("view_sources",{}):
		check122(str(source).begins_with("res://scripts/") and FileAccess.get_sha256(source)==str(capture.view_sources[source]),"Rendering source changed since capture: "+str(source))
	check122(capture.get("view_sources",{}).has("res://scripts/visual/rider_view.gd"),"Input omits original renderer fingerprint")
	if not failures122.is_empty():print(failures122);quit(2);return
	if DirAccess.make_dir_recursive_absolute(folder122)!=OK:quit(2);return
	root.size=Vector2i(1240,662);root.content_scale_size=root.size
	RenderingServer.set_default_clear_color(Color("21382f"))
	provenance122={"input":input122,"input_sha256":FileAccess.get_sha256(input122),"view_sources":capture.view_sources,
		"capture_driver_sha256":capture.get("driver_sha256",""),"render_driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_render_support.gd")}
	var count=0
	for entry in capture.captures:
		count+=1
		var path=str(entry.get("file",""))
		check122(safe_source122(path) and normalized122(path).get_base_dir()==normalized122(input122).get_base_dir(),"Capture path outside original run")
		check122(normalized122(path)==normalized122(input122.get_basename()+"-capture-%02d.bin" % count),"Unexpected capture filename/order")
		check122(FileAccess.get_sha256(path)==str(entry.get("sha256","")),"Natural capture SHA mismatch")
		if not failures122.is_empty():break
		var file=FileAccess.open(path,FileAccess.READ)
		if file==null:check122(false,"Cannot read natural capture");break
		check122(file.get_length()==int(entry.get("bytes",-1)),"Natural capture size mismatch")
		var payload:Variant=file.get_var(false)
		var consumed=file.get_position()==file.get_length()
		file.close()
		check122(payload is Dictionary and value_only122(payload) and consumed,"Capture is not a single value-only payload")
		if not payload is Dictionary:break
		check122(payload.get("kind","")=="natural_rider_snapshot122_v1" and int(payload.get("index",0))==count,"Capture kind/index mismatch")
		check122(identity_equal122(payload.get("identity",{}),entry.get("identity",{})) and absf(float(payload.get("time",-1))-float(entry.get("time",-2)))<.00000001,"Capture identity/time mismatch")
		check122(payload.get("had_natural_hit",null)==entry.get("had_natural_hit",null),"Capture hit label mismatch")
		check122(payload.get("view_sources",{})==capture.view_sources,"Capture source registry differs")
		check122(payload.get("fighters",[]).size()==2,"Capture missing a rider")
		if not failures122.is_empty():break
		for fighter in payload.fighters:
			check122(fighter.has("_body_pose115") and fighter.has("stats"),"Recorded body/stats missing")
			check122(not bool(fighter.get("unseated",false)),"Detached snapshot requires original fallen renderer; do not conceal rider")
		if not failures122.is_empty():break
		await render122(entry,payload)
	check122(rendered122.size()==10,"Not all natural captures rendered")
	var output=FileAccess.open(folder122.path_join("report.json"),FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"provenance":provenance122,"captures":rendered122,
		"scope":"Isolated GPU rendering of ten recorded natural rider body snapshots, both facings, using original RiderView/horse art. Camera translation and uniform scale only; no input, reintegration, authored pose, changed body snapshot or simulated time advance.",
		"limits":"Sparse frames are not continuous motion/video, normal-speed human observation or actual gameplay. Horse skin is initialized from saved gait at zero presentation time; persistent cross-frame planted-hoof history was not captured. No motion-quality, FPS or audio acceptance claim.",
		"reference_ledger":{"qa_release_checklists":"read","visual_verification":"read","engine":"project Godot4.5.1 unchanged","platform_scope":"Windows source isolated snapshot only; no mobile/export"}},"\t"))
	output.close();print("NATURAL_RENDER122 ",failures122);quit(0 if failures122.is_empty() else 1)
