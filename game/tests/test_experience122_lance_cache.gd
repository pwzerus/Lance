extends SceneTree
## Paired native GPU output and draw-CPU comparison, with original physics
## and artwork untouched. This isolates drawing; it is not a match FPS claim.
const REFERENCE_SHA122="d499832bb6e18735db20cb0b3e9af4ac3c7c9beb4786e61960f03fcf664ebf69"
const PIXEL_SHADER=preload("res://scripts/visual/mounted_pixel.gdshader")
const VIEW_SIZE=Vector2i(1320,800)
var failures:Array[String]=[]
var path=""
var folder=""
var frames=24

class Probe122 extends Node2D:
	var art:Script
	var config:Dictionary
	var recoil=0.0
	var motion_time=0.0
	var elapsed_us=0
	var calls=0
	func _draw()->void:
		var started=Time.get_ticks_usec()
		art.draw(self,config.stats,Vector2.ZERO,float(config.angle),float(config.length),bool(config.broken),recoil,str(config.mode),int(config.layer),motion_time)
		elapsed_us=Time.get_ticks_usec()-started
		calls+=1

func _initialize()->void:call_deferred("run")

func check(value:bool,message:String)->void:
	if not value and message not in failures:failures.append(message)

func fixtures()->Array:
	var result=[]
	var kinds=["light","standard","stout","long"]
	for kind_index in range(4):
		for layer in range(3):
			for facing in [1,-1]:
				var quality=[0,2,5,5][kind_index]
				var reach=[247.0,270.0,300.0,340.0][kind_index]
				var broken=(kind_index+layer+(1 if facing<0 else 0))%3==0
				result.append({"stats":{"lance_type":kinds[kind_index],"lance_quality":quality,"lance_era":[0,1,4,3][kind_index],"reach":reach,"heraldry":"bend" if kind_index%2==0 else "chequy"},
					"length":66.0 if broken else reach,"broken":broken,"layer":layer,"facing":facing,
					"mode":"arena" if (kind_index+layer)%2==0 else "war","angle":(-.08 if facing>0 else .08)})
	return result

func outline_matches(art:Script,config:Dictionary,recoil:float)->bool:
	var upper=[];var lower=[]
	var start=0.0 if int(config.layer)==2 else -67.0
	var end=0.0 if int(config.layer)==1 else float(config.length)-(0.0 if bool(config.broken) else 16.0)
	for index in range(25):
		var distance=lerpf(start,end,float(index)/24.0)
		var radius=art.radius(config.stats,distance,maxf(120.0,float(config.stats.reach)))
		upper.append(Vector2(distance,-radius));lower.push_front(Vector2(distance,radius))
	var full=art._mapped(upper+lower,Vector2.ZERO,float(config.angle),float(config.length),bool(config.broken),recoil)
	return full.slice(0,25).to_byte_array()==art._mapped(upper,Vector2.ZERO,float(config.angle),float(config.length),bool(config.broken),recoil).to_byte_array() and full.slice(25,50).to_byte_array()==art._mapped(lower,Vector2.ZERO,float(config.angle),float(config.length),bool(config.broken),recoil).to_byte_array()

func run()->void:
	var reference_path="";var candidate_path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--reference="):reference_path=arg.trim_prefix("--reference=")
		if arg.begins_with("--candidate="):candidate_path=arg.trim_prefix("--candidate=")
		if arg.begins_with("--frames="):frames=clampi(int(arg.trim_prefix("--frames=")),8,120)
	var state=root.get_node("GameState")
	if path.is_empty() or folder.is_empty() or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")=="" or not "qa_" in state.save_path:
		quit(2);return
	if reference_path.is_empty() or candidate_path.is_empty() or FileAccess.get_sha256(reference_path).to_lower()!=REFERENCE_SHA122:quit(2);return
	var reference=load(reference_path);var candidate=load(candidate_path)
	if reference==null or candidate==null:quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	RenderingServer.set_default_clear_color(Color("18342a"))
	var configs=fixtures()
	var viewports:Array[SubViewport]=[];var probes=[]
	for side in range(2):
		var viewport=SubViewport.new();viewport.size=VIEW_SIZE;viewport.disable_3d=true
		viewport.world_2d=World2D.new();viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(viewport);viewports.append(viewport)
		var group=[]
		for index in range(configs.size()):
			var probe=Probe122.new();probe.config=configs[index];probe.art=reference if side==0 else candidate
			probe.position=Vector2((index%3)*440+(75 if int(configs[index].facing)>0 else 365),int(index/3)*100+50)
			probe.scale=Vector2(.75*int(configs[index].facing),.75)
			var pixel=ShaderMaterial.new();pixel.shader=PIXEL_SHADER;probe.material=pixel
			viewport.add_child(probe);group.append(probe)
		probes.append(group)
	var rows=[];var old_total=0;var new_total=0;var measured_frames=0
	var recoil_values=[-.75,0.0,.75,-.12,.03,1.0,-1.0]
	for frame in range(frames):
		# Alternate the reference between both viewport RIDs, controlling which
		# renderer runs first without changing either weapon's input or pixels.
		var ref_index=frame%2;var new_index=1-ref_index
		var recoil:float=recoil_values[frame%recoil_values.size()]
		for side in range(2):
			for probe in probes[side]:
				probe.art=reference if side==ref_index else candidate
				probe.recoil=recoil;probe.motion_time=frame*.173;probe.calls=0;probe.queue_redraw()
		for config in configs:check(outline_matches(reference,config,recoil),"Mapped outline order/bytes changed")
		await process_frame;await RenderingServer.frame_post_draw
		var old_image=viewports[ref_index].get_texture().get_image()
		var new_image=viewports[new_index].get_texture().get_image()
		var old_bytes=old_image.get_data();var new_bytes=new_image.get_data()
		var same=old_image.get_size()==new_image.get_size() and old_image.get_format()==new_image.get_format() and old_bytes==new_bytes
		check(same,"Reference/candidate viewport pixels differ at frame "+str(frame))
		var old_us=0;var new_us=0;var visible_fixtures=0
		var background=old_image.get_pixel(0,0)
		for index in range(configs.size()):
			var old:Probe122=probes[ref_index][index];var current:Probe122=probes[new_index][index]
			check(old.calls==1 and current.calls==1,"Expected one draw per fixture and viewport")
			old_us+=old.elapsed_us;new_us+=current.elapsed_us
			var distance=-30.0 if int(configs[index].layer)==1 else 30.0
			var point=old.transform*reference.surface(Vector2.ZERO,float(configs[index].angle),distance,0.0,float(configs[index].length),bool(configs[index].broken),recoil)
			if old_image.get_pixelv(Vector2i(point.round()))!=background:visible_fixtures+=1
		check(visible_fixtures==configs.size(),"Viewport omitted a lance fixture")
		if frame>=4:old_total+=old_us;new_total+=new_us;measured_frames+=1
		rows.append({"frame":frame,"reference_viewport":ref_index,"recoil":recoil,"motion_time":frame*.173,"same_pixels":same,"visible_fixtures":visible_fixtures,"old_us":old_us,"new_us":new_us,"measured_cpu":frame>=4})
		if frame in [0,1,2,frames-1] or not same:
			old_image.save_png(folder+"/reference_%03d.png"%frame);new_image.save_png(folder+"/candidate_%03d.png"%frame)
		if not same:break
	var report={"passed":failures.is_empty(),"failures":failures,"fixtures":configs,"rows":rows,
		"reference_sha256":FileAccess.get_sha256(reference_path),"candidate_sha256":FileAccess.get_sha256(candidate_path),
		"cpu":{"warmup_frames":4,"measured_frames":measured_frames,"old_us":old_total,"new_us":new_total,"candidate_ratio":float(new_total)/maxi(1,old_total)},
		"scope":"Actual isolated GPU paired fixed-input lances, production pixel shader, exact viewport bytes and mapped-outline bytes; light/standard/stout/long, both facings, broken/intact, rear/front/whole layers, bent shafts and animated pennons. CPU spans measure only native drawing submission; this is not natural match FPS, physics, input or hit-mark acceptance. Production files are unchanged."}
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	quit(0 if failures.is_empty() else 1)
