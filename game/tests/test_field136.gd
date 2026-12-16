extends "test_play087.gd"
## Rendered evidence only. PNG readbacks interrupt timing, so do not use
## this session as a clean performance sample.
var match136:WeakRef
var directory136=""
var seed136=87097
var stages136={}
var need136=1

func prepare(battle,_seed:int)->void:
	super.prepare(battle,seed136)
	match136=weakref(battle)
	if not RenderingServer.frame_post_draw.is_connected(frame136):
		RenderingServer.frame_post_draw.connect(frame136)

func frame136()->void:
	var b=match136.get_ref()
	if not is_instance_valid(b) or not is_instance_valid(b.effects) or not b.presentation_ready:return
	var stage=""
	var fx=b.effects
	if fx.bodies.size()<need136:
		if b.match_model.phase=="charge" and not stages136.has("charge"):stage="charge"
	else:
		var active=fx.bodies[0]
		if not is_instance_valid(active) or b.is_finished:return
		if active.settled:stage="settled"
		elif active.grounded:stage="landing" if active.ground_age<.14 else "slide"
		elif active.age>.1:stage="air"
		else:stage="release"
	if stage=="" or stages136.has(stage):return
	var positions=[]
	for actor in fx.bodies:
		if not is_instance_valid(actor):continue
		var point=actor.get_global_transform_with_canvas().origin
		positions.append({"age":actor.age,"screen":[point.x,point.y],"grounded":actor.grounded,"settled":actor.settled})
		check(point.is_finite(),"Invalid camera projection")
	var picture=root.get_texture().get_image()
	check(picture!=null and picture.save_png(directory136+"/"+stage+".png")==OK,"Missing fall capture")
	var opacities=[]
	for rider in b.riders:
		check(rider.visible and is_equal_approx(rider.modulate.a,1.0),"Mounted rider faded")
		check(rider.horse_opacity>=.319 and rider.horse_opacity<=1.0,"Mount opacity outside range")
		opacities.append(rider.horse_opacity)
	stages136[stage]={"riders":positions,"phase":b.match_model.phase,"scale":Engine.time_scale,"mount_opacity":opacities}

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):directory136=arg.trim_prefix("--folder=")
		if arg.begins_with("--repeat-seed="):seed136=int(arg.trim_prefix("--repeat-seed="))
		if arg=="--both":need136=2
	await super.run()
	var path=directory136+"/report.json"
	if not FileAccess.file_exists(path):return
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	for key in ["charge","air","landing","slide"]:
		check(stages136.has(key),"Missing "+key)
	for row in report.matches:row.seed=seed136
	report.frames=stages136
	report.scope="GPU fall captures with ordinary play, rendered results and replay. PNG capture pauses are not benchmark data."
	report.passed=failures.is_empty()
	report.failures=failures
	var out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify(report))
	out.close()
