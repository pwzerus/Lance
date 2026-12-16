extends SceneTree
## Compare all submitted cloth vertices and all mounted crest landmarks with
## the original equations, including the UV round trip used by the renderer.
const Gait=preload("res://scripts/visual/horse_gait.gd")
const Surface=preload("res://scripts/core/horse_surface.gd")
const Coat136=preload("res://scripts/visual/horse_skin.gd")
var failures=[]
func _initialize()->void:call_deferred("run")

func original(source:Vector2,pose:Dictionary)->Vector2:
	var weight=smoothstep(0,.85,(source-Surface.NECK_BASE).dot(Surface.POLL-Surface.NECK_BASE)/(Surface.POLL-Surface.NECK_BASE).length_squared())*smoothstep(860,1000,source.x)
	var pivot=Surface.rest_point(Surface.NECK_BASE)
	var local=pivot+(Surface.rest_point(source)-pivot).rotated(float(pose.neck)*weight)+Vector2(pose.neck_offset)*weight
	local=local.lerp(Surface.head_transform(pose)*Surface.rest_point(source),Surface.head_weight(source))
	return Surface.PIVOT+(local-Surface.PIVOT).rotated(float(pose.pitch))+Vector2(pose.offset)

func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if not "--test-profile" in OS.get_cmdline_user_args() or not root.get_node("GameState").save_path.contains("qa_") or path.is_empty() or FileAccess.file_exists(path):
		quit(2)
		return
	var skin=Coat136.new()
	skin._prepare_cloth()
	var old=PackedVector2Array()
	old.resize(91)
	var tests=0
	var crest=0
	var before=0
	var after=0
	var maximum=0.0
	for garment in ["linen","wool","velvet"]:
		skin.set_caparison(garment,"bend")
		if skin.caparison==null or skin.cloth_points.size()!=91 or skin.cloth_indices.size()!=432:
			failures.append("Missing garment or topology: "+garment)
			continue
		for tick in range(480):
			var phase=tick*.081
			var speed=clampf(570.0-absf(tick-240.0)*2.5,0.0,530.0)
			var drive=clampf((240-tick)/42.0,-1.0,1.0)
			var pose=Gait.body(phase,speed,speed>0.0,drive,sin(phase),.6)
			skin.cloth_pose=pose
			skin.advance_cloth(1.0/60.0,speed,drive,phase)
			var started=Time.get_ticks_usec()
			for i in range(91):
				var source=skin.cloth_uv[i]*Coat136.SOURCE_TEXTURE_SIZE
				old[i]=original(source,pose)+skin.cloth_offset(source)
			before+=Time.get_ticks_usec()-started
			started=Time.get_ticks_usec()
			skin._cloth_vertices136()
			after+=Time.get_ticks_usec()-started
			for i in range(91):
				maximum=maxf(maximum,old[i].distance_to(skin.cloth_points[i]))
				tests+=1
			for point in Surface.CREST:
				maximum=maxf(maximum,original(point,pose).distance_to(Surface.neck_point(point,pose)))
				crest+=1
	if maximum!=0.0:failures.append("Changed geometry: "+str(maximum))
	var result={"passed":failures.is_empty(),"failures":failures,"vertices":tests,"crest":crest,
		"max_error":maximum,"reference_us":before,"candidate_us":after,"scope":"CPU geometry calculation only, not frame rate"}
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify(result))
	file.close()
	print("CLOTH136 ",result)
	quit(0 if failures.is_empty() else 1)
