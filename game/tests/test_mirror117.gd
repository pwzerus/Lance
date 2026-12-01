extends "test_support115.gd"
## Separate camera-dependent rig projection from a true mirror of one physical
## capture. A reflected solver must not invent a preferred screen direction.
func run() -> void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path.is_empty() or FileAccess.file_exists(path) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	var model=Model.new();model.fighters[0].x=0;model.fighters[0].lane_y=0;model._ensure_body115(0)
	var source:Dictionary=model.bodies115[0].captured.data
	var reflected=mirror_capture117(source)
	var records=[]
	for zone in ["head","body","flank","shield"]:
		for speed in [210.0,480.0]:
			var right=Body.new();right.build(source);right.guide_strength=0;right.set_muscles(0.0,{})
			var left=Body.new();left.build(reflected);left.guide_strength=0;left.set_muscles(0.0,{})
			for body in [right,left]:
				body.v=Vector2(speed*body.facing,0);body.pelvis_v=body.v;body.vel.fill(body.v)
			var point=point_for(right,zone,true);var impulse=Vector2(-70.0*500.0*speed/480.0,0)
			right.apply_impulse115(zone,point,impulse)
			left.apply_impulse115(zone,point*Vector2(-1,1),impulse*Vector2(-1,1))
			var peak=0.0;var first_error=-1.0;var trace=[]
			for tick in range(4*120):
				right.step(1.0/120.0);left.step(1.0/120.0)
				var error=right.x.distance_to(left.x*Vector2(-1,1))
				error=maxf(error,right.pelvis_x.distance_to(left.pelvis_x*Vector2(-1,1)))
				for index in range(Body.COUNT):error=maxf(error,right.p[index].distance_to(left.p[index]*Vector2(-1,1)))
				peak=maxf(peak,error)
				if error>.1 and first_error<0:first_error=(tick+1)/120.0
				if tick%12==0:trace.append({"time":(tick+1)/120.0,"error":error,"right_com":right.system_centre(),"left_com":left.system_centre(),"right_contacts":right.contacts.keys(),"left_contacts":left.contacts.keys()})
				if not right.x.is_finite() or not left.x.is_finite():failures.append("Nonfinite reflection "+str([zone,speed]));break
			records.append({"zone":zone,"speed":speed,"peak_error":peak,"first_error":first_error,"trace":trace})
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":records,
		"scope":"Isolated geometric reflection diagnostic, neutral free body. Does not make distinct 2.5D camera projections equivalent or prove naturalness."},"\t"))
	print("MIRROR117 ",failures);quit(0 if failures.is_empty() else 1)

func mirror_capture117(source:Dictionary) -> Dictionary:
	var result=source.duplicate(true)
	result.facing=-int(source.facing)
	result.angular_velocity=-float(source.angular_velocity)
	for key in ["com","com_velocity","down","waist","pelvis_down","shield_basis_x","shield_basis_y"]:
		result[key]=Vector2(source[key])*Vector2(-1,1)
	for key in ["corners","points","velocities","boot_n","boot_f","shield","head"]:
		var points=PackedVector2Array()
		for point in source[key]:points.append(Vector2(point)*Vector2(-1,1))
		result[key]=points
	for key in source.anchors:result.anchors[key]=Vector2(source.anchors[key])*Vector2(-1,1)
	return result
