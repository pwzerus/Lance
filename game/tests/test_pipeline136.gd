extends "test_body_groups_current123.gd"
## Compare every displayed position, joint speed, ground contact, rest test,
## landing event and 120 Hz timestamp with the original inline solver.
const FX136=preload("res://scripts/visual/impact_fx.gd")
const Pipeline136=preload("res://scripts/visual/fall_pipeline136.gd")

class Survivor:
	extends RefCounted
	var calls:=0
	func advance_terminal_pose113(_dt:float)->void:
		calls+=1

var paired136:=false
var angular_error136:=0.0
var angular_roundoff136:=0

# A simultaneous fall moves the second solve from main to worker. Windows
# scalar math can differ at the last bit of a double. Measure that difference
# for trunk, pelvis and shield angular rates only. Still check all other fields, including
# positions, actual angles, vertex velocities, displayed pose and events.
func body_difference123(a,b)->String:
	if not paired136:return super.body_difference123(a,b)
	for key in body_fields123:
		var x=a.get(key)
		var y=b.get(key)
		if equal123(x,y):continue
		if key in ["omega","pelvis_omega","shield_omega115"] and typeof(x)==TYPE_FLOAT and typeof(y)==TYPE_FLOAT:
			var error:=absf(float(x)-float(y))
			angular_error136=maxf(angular_error136,error)
			if error<=1.0e-13:
				angular_roundoff136+=1
				continue
		return "body."+str(key)
	return ""

func run()->void:
	var args=OS.get_cmdline_user_args()
	var state=root.get_node("GameState")
	var selected:Array[int]=[]
	for arg in args:
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--ids="):
			for n in arg.trim_prefix("--ids=").split(","):selected.append(int(n))
	if not "--test-profile" in args or not state.save_path.contains("qa_") or report_path.is_empty() or FileAccess.file_exists(report_path):
		quit(2)
		return
	if selected.is_empty():selected.assign(SHARED_IDS123)
	body_fields123.assign(Pipeline136.LIVE+Pipeline136.BUFFERS+["targets","tone","rest","rest_all","guide_strength","conscious","facing","ground"])
	var steps=0
	paired136="--handover" in args
	for id in selected:
		var result=handover136(id,state.items) if "--handover" in args else pair136(id,state.items)
		rows123.append(result)
		steps+=int(result.get("consumed",0))
		if not failures.is_empty():break
		await process_frame
	check(steps>0,"No private steps consumed")
	var file=FileAccess.open(report_path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"rows":rows123,"passed":failures.is_empty(),"failures":failures,"steps":steps,"angular_max":angular_error136,"angular_samples":angular_roundoff136}))
	file.close()
	print("PIPELINE136 ",rows123.size()," pairs ",steps," checks: ",failures.slice(0,2))
	quit(0 if failures.is_empty() else 1)

func capture136(id:int,items:Array,stage:Node2D,fx=null):
	var item=shared_source123(id,items,Body117)
	var model=item.model
	var f:Dictionary=item.fighter
	var impulse={}
	for tick in range(900):
		var physical=model.bodies115[0]
		if tick==144:
			impulse={"zone":item.zone,"position":point_for_current123(physical.body,item.zone,id%3==0),"direction":-int(item.facing),"impulse":item.force,"defender_speed":f.speed,"ko_reason":"impact"}
			physical.queue_hit(impulse)
			if id%3==0:f.unconscious=true;f.ko=true
		f.x+=float(f.speed)*int(item.facing)/120.0
		f.gait_phase+=TAU*MODEL123.Gait.frequency(float(f.speed))/120.0
		model._advance_body115(0,DT123)
		if physical.detached:
			var actor
			if fx!=null:
				fx.fall(f,int(impulse.direction),impulse,null,model.take_body115(0))
				actor=fx.bodies[-1]
			else:
				actor=Fallen.new()
				stage.add_child(actor)
				actor.setup(f,impulse,null,model.take_body115(0))
			actor.set_process(false)
			actor.visual.set_process(false)
			actor.far_leg.set_process(false)
			return actor
	return null

func pair136(id:int,items:Array)->Dictionary:
	var stage=Node2D.new()
	root.add_child(stage)
	var actors=[capture136(id,items,stage),capture136(id,items,stage)]
	if actors[0]==null or actors[1]==null:
		check(actors[0]==actors[1],"Release mismatch",{"id":id})
		stage.free()
		return {"id":id,"detached":false}
	var fx=[FX136.new(),FX136.new()]
	var survivors=[Survivor.new(),Survivor.new()]
	var events=[[],[]]
	for n in range(2):
		stage.add_child(fx[n])
		fx[n].set_process(false)
		fx[n].pipeline_disabled136=n==0
		fx[n].bodies.append(actors[n])
		connect_events122(actors[n],events[n])
	var checked=0
	for frame in range(550):
		# Cancelling the queue leaves the original at the last consumed
		# state. Exercise that switch before, during and after ground contact.
		if id%3==0 and frame==80:
			fx[1]._stop_pipeline136()
			fx[1].pipeline_disabled136=true
		for _callback in range(1+frame%3):
			var dt=DT123*([.15,.35,.7,1.][frame%4] if frame<70 else 1.0)
			for i in range(2):fx[i].advance_terminal135(survivors[i],dt)
			checked+=1
			var difference=actor_difference123(actors[0],actors[1])
			if not difference.is_empty() or not equal123(events[0],events[1]):
				print("STATE ",id," ",frame," ",checked," ",difference)
				check(false,"Divergent fall",{"id":id,"frame":frame,"tick":checked,"field":difference})
				break
		for i in range(2):fx[i]._present_falls135(DT123*2)
		if not failures.is_empty():break
		if actors[0].settled or actors[0].age>6.0:break
	var stream=fx[1]
	stream._stop_pipeline136()
	check(stream.ahead_failures136==0 and stream.ahead_steps136>0,"Unexpected fallback",{"id":id})
	check(stream.ahead_jobs136==stream.ahead_joins136 and stream.ahead_peak136<=Pipeline136.CAPACITY,"Queue bounds or shutdown",{"id":id})
	check(survivors[0].calls==checked and survivors[1].calls==checked,"Skipped survivor",{"id":id})
	check(equal123(events[0],events[1]),"Landing event mismatch",{"id":id})
	var result={"id":id,"detached":true,"checks":checked,"consumed":stream.ahead_steps136,"jobs":stream.ahead_jobs136,
		"joined":stream.ahead_joins136,"peak":stream.ahead_peak136,"wait_us":stream.ahead_us136,"age":actors[1].age}
	stage.free()
	return result

# Release the other rider between two physics ticks of a display frame.
# A second case exits the scene with a worker still owning a private body.
func pair_difference136(a,b)->String:
	var mismatch=body_difference123(a.body,b.body)
	if not mismatch.is_empty():return mismatch
	if a.transform!=b.transform:return "actor.transform"
	for property in a.get_property_list():
		if not (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE) or str(property.name)=="body":continue
		# This property mirrors body.omega, already checked above.
		if property.name=="angular_velocity" and a.angular_velocity==a.body.omega and b.angular_velocity==b.body.omega:continue
		if not equal123(a.get(property.name),b.get(property.name)):return "actor."+str(property.name)
	return ""

func handover136(id:int,items:Array)->Dictionary:
	var stage=Node2D.new()
	root.add_child(stage)
	var fx=[FX136.new(),FX136.new()]
	var pilots=[Survivor.new(),Survivor.new()]
	var events=[[],[]]
	var early=id%4==0
	var boundary=1 if early else 19+28*(id%5)
	for i in range(2):
		stage.add_child(fx[i])
		fx[i].set_process(false)
		fx[i].pipeline_disabled136=i==0
		var first=capture136(id,items,stage,fx[i])
		if first==null:
			stage.free()
			return {"id":id,"detached":false}
		connect_events122(first,events[i])
	var checks=0
	var ticks=0
	var job=null
	var interrupted=[]
	var stream=fx[1]
	for frame in range(380):
		for callback in range(2):
			for i in range(2):fx[i].advance_terminal135(pilots[i],DT123)
			ticks+=1
			if ticks==boundary:
				job=stream.pipeline136
				check(job!=null,"No lookahead before transfer",{"id":id})
				if early:break
				for i in range(2):
					var second=capture136(22 if id%2 else 35,items,stage,fx[i])
					if second==null:
						check(false,"Missing second dismount",{"id":id})
						stage.free()
						return {}
					connect_events122(second,events[i])
				check(stream.pipeline136==null,"Retained queue after second release",{"id":id})
		if early:break
		var interval=DT123*2.0
		if ticks>boundary+3:
			interval=DT123*[.25,0.0,1.,1.75,2.,3.,6.][frame%7]
		for i in range(2):fx[i]._present_falls135(interval)
		for index in range(stream.bodies.size()):
			var key=pair_difference136(fx[0].bodies[index],stream.bodies[index])
			check(key.is_empty(),"Handover "+key,{"id":id,"frame":frame,"index":index})
			checks+=1
		check(equal123(events[0],events[1]),"Handover landing mismatch",{"id":id,"frame":frame})
		if id%8==5 and stream.pair_consumed136>=20:
			interrupted=stream.pair_streams136.values()
			break
		if not failures.is_empty() or stream.falls_settled():break
	check(pilots[0].calls==ticks and pilots[1].calls==ticks,"Terminal clock mismatch",{"id":id})
	check(stream.ahead_failures136==0 and stream.ahead_steps136>0,"Unexpected fallback",{"id":id})
	if not early:
		check(stream.bodies.size()==2 and stream.pair_consumed136>0,"Missing pair",{"id":id})
		if interrupted.is_empty():
			check(stream.falls_settled() and stream.pair_streams136.is_empty(),"Unfinished pair",{"id":id})
			check(stream.ahead_jobs136==stream.ahead_joins136 and stream.ahead_peak136<=Pipeline136.CAPACITY,"Pair queue mismatch",{"id":id})
	var row={"id":id,"checks":checks,"early_exit":early,"boundary":boundary,"consumed":stream.ahead_steps136,
		"pair_steps":stream.pair_consumed136,"pair_abort":interrupted.size(),"total_jobs":stream.ahead_jobs136,"total_joined":stream.ahead_joins136}
	stage.free()
	for active in interrupted:
		row.total_jobs+=active.submitted
		row.total_joined+=active.joined
		check(active.submitted>0 and active.submitted==active.joined and active.task<0 and active.ready.is_empty(),"Leaked pair on exit",{"id":id})
	check(job!=null and job.submitted>0 and job.joined==job.submitted and job.ready.is_empty() and job.task<0,"Leaked jobs on handover",{"id":id})
	if job!=null:
		row.jobs=job.submitted
		row.joined=job.joined
	return row
