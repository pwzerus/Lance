extends "test_workers117.gd"
## Diagnostic-only method timing. Nested spans overlap and timers add cost.
class ProfileBody117:
	extends "res://scripts/visual/rider_body114.gd"
	var profile117:Dictionary={}
	func record117(name:String,at:int)->void:
		var row:Dictionary=profile117.get(name,{"us":0,"calls":0})
		row.us+=Time.get_ticks_usec()-at;row.calls+=1;profile117[name]=row
	func _solve_joint(joint:Joint115,h:float)->void:
		var at=Time.get_ticks_usec();super._solve_joint(joint,h);record117("joint",at)
	func _solve_bone(bone:Bone115)->void:
		var at=Time.get_ticks_usec();super._solve_bone(bone);record117("bone",at)
	func _extension_contact(key:String,part:String)->void:
		var at=Time.get_ticks_usec();super._extension_contact(key,part);record117("extension_"+key,at)
	func _solve_torso_contacts()->void:
		var at=Time.get_ticks_usec();super._solve_torso_contacts();record117("chest_floor",at)
	func _solve_pelvis_contacts115()->void:
		var at=Time.get_ticks_usec();super._solve_pelvis_contacts115();record117("pelvis_floor",at)
	func _damp_joints(h:float)->void:
		var at=Time.get_ticks_usec();super._damp_joints(h);record117("damping",at)
	func _leg_tissue117(pair:Array,hip_ratio:float,knee_ratio:float,slack:float,cap:float,h:float,damp:bool=false)->void:
		var at=Time.get_ticks_usec();super._leg_tissue117(pair,hip_ratio,knee_ratio,slack,cap,h,damp);record117("leg_tissue",at)
	func _abdominal_contact116(h:float,damp:bool=false)->void:
		var at=Time.get_ticks_usec();super._abdominal_contact116(h,damp);record117("abdomen",at)

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	var rows=[]
	for zone in ["head","body","shield"]:
		var stage=Node2D.new();root.add_child(stage)
		var old=make_actor(stage,zone,1,false,false);old.set_process(false)
		var measured=make_actor(stage,zone,1,false,false);measured.set_process(false)
		measured.body=Clone117.clone_body115(measured.body,ProfileBody117)
		var timing=[0,0];var error=0.0;var sleep_exact=true
		for tick in range(720):
			for index in ([0,1] if tick%2==0 else [1,0]):
				var at=Time.get_ticks_usec()
				(old if index==0 else measured).advance(1.0/120.0)
				timing[index]+=Time.get_ticks_usec()-at
			error=maxf(error,compare117(old.body,measured.body))
			sleep_exact=sleep_exact and old.settled==measured.settled and old.age==measured.age
		check(error==0.0 and sleep_exact,"Instrumentation preserves state and rest",{"zone":zone,"error":error,"sleep":sleep_exact})
		rows.append({"zone":zone,"actor_us":timing,"methods":measured.body.profile117.duplicate(true),"maximum_error":error,"sleep_exact":sleep_exact})
		stage.free()
	FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Pure-body inherited timing probe, three controlled captures. Nested method times overlap and add measurement cost. Not a whole-game or uninstrumented FPS benchmark."},"\t"))
	quit(0 if failures.is_empty() else 1)
