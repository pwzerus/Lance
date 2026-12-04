extends SceneTree
## Shared production-only entry guard and provenance for local body contracts.
const CatalogueContract123=preload("res://scripts/core/catalogue.gd")
const ModelContract123=preload("res://scripts/core/joust_match.gd")
const BodyContract123=preload("res://scripts/visual/rider_body114.gd")
const RigContract123=preload("res://scripts/core/rider_rig115.gd")
const FallenContract123=preload("res://scripts/visual/fallen_rider.gd")
var output_contract123=""
var sources_contract123:Dictionary={}

func begin_contract123()->bool:
	var args:Dictionary={}
	for arg in OS.get_cmdline_user_args():
		if arg=="--test-profile":continue
		if not arg.begins_with("--report=") or args.has("report"):return false
		args.report=arg.trim_prefix("--report=")
	output_contract123=str(args.get("report","")).replace("\\","/")
	var state=root.get_node_or_null("GameState")
	if output_contract123.is_empty() or not output_contract123.is_absolute_path() or output_contract123.begins_with("res://") or output_contract123.begins_with("user://") or output_contract123!=output_contract123.simplify_path():return false
	if FileAccess.file_exists(output_contract123) or not DirAccess.dir_exists_absolute(output_contract123.get_base_dir()):return false
	if state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():return false
	collect_sources_contract123("res://scripts",["gd"])
	collect_sources_contract123("res://data",["json"])
	for path in [get_script().resource_path,"res://tests/support/body_contract123.gd","res://project.godot"]:
		sources_contract123[path]=FileAccess.get_sha256(path)
	return not sources_contract123.is_empty()

func collect_sources_contract123(folder:String,extensions:Array)->void:
	var directory=DirAccess.open(folder)
	if directory==null:return
	for name in directory.get_files():
		if name.get_extension() in extensions:
			var path=folder.path_join(name)
			sources_contract123[path]=FileAccess.get_sha256(path)
	for name in directory.get_directories():collect_sources_contract123(folder.path_join(name),extensions)

func sources_unchanged_contract123()->bool:
	for path in sources_contract123:
		if str(sources_contract123[path]).is_empty() or FileAccess.get_sha256(path)!=sources_contract123[path]:return false
	return true

func finish_contract123(report:Dictionary)->bool:
	if FileAccess.file_exists(output_contract123):return false
	var stream=FileAccess.open(output_contract123,FileAccess.WRITE)
	if stream==null:return false
	stream.store_string(JSON.stringify(report,"\t"))
	stream.flush()
	return stream.get_error()==OK

func capture_frame_contract123(capture:Dictionary,facing:int)->Dictionary:
	# Independent zero-step registration oracle: only captured source frames,
	# anchors and particles are used, never Body's COM or Rig.body_pose output.
	var pose:Dictionary=capture.pose.duplicate(true)
	var torso:Transform2D=pose.torso_transform
	var shield:Transform2D=capture.shield_frame
	pose.head_base_transform=capture.head_base
	pose.head_rotation=0.0
	pose.pelvis_deform=Transform2D.IDENTITY
	pose.shield_transform=shield
	pose.shield_center=shield.origin
	pose.shield_grip=pose.left.hand
	return {"pose":pose,"legs":capture.legs.duplicate(true),"points":PackedVector2Array(capture.data.points),
		"head":torso*Transform2D(capture.head_base)*Vector2(0,-111),"body":torso*Vector2(0,-44),
		"pelvis_frame":torso,"flank":torso*Vector2(-6*facing,-10),"rider_origin":torso.origin,
		"hand":pose.right.hand,"shield_transform":shield,"shield_center":shield.origin,"shield_grip":pose.left.hand}
