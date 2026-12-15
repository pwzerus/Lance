extends "test_play087.gd"
## Full Windows match with only two touch indices. The base driver uses one
## viewport click at the results to replay. No desktop input, autoplay, direct
## stat/pose edits, manufactured contact or touchscreen-device claim.
const LEFT=Vector2(168,525)
const RIGHT=Vector2(1150,421)
var watched:WeakRef
var current_pass=0
var stage=0
var due=0.0
var sample={}
var attempts=[]
var folder=""
var completed=0
var finished_once=false
var width=1280

func finger(index:int,point:Vector2,down:bool)->void:
	var e=InputEventScreenTouch.new()
	e.index=index
	e.position=point
	e.pressed=down
	root.push_input(e,true)

func move_finger(index:int,point:Vector2)->void:
	var e=InputEventScreenDrag.new()
	e.index=index
	e.position=point
	root.push_input(e,true)

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	battle.autoplay=false
	watched=weakref(battle)
	current_pass=0
	finished_once=false
	stage=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--thumb-width="):width=clampi(int(arg.trim_prefix("--thumb-width=")),960,1600)
	root.size=Vector2i(width,540 if width!=1280 else 720)
	if not process_frame.is_connected(probe):process_frame.connect(probe)

func probe()->void:
	var b=watched.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready:return
	if b.is_finished:
		if not finished_once:
			check(b.touch_roles.is_empty(),"result retained touch")
			finished_once=true
			completed+=1
		return
	var m=b.match_model
	if m.phase!="charge":return
	var now:float=m.time_elapsed
	var rider:Dictionary=m.fighters[0]
	var gap:float=m.fighters[1].x-rider.x
	if current_pass!=m.pass_number:
		current_pass=m.pass_number
		stage=0
		due=now+.1
		sample={"pass":current_pass,"start":now,"merged":false,"guard":false,"boost":false}
		attempts.append(sample)
		check(b.touch_roles.is_empty(),"new round retained contacts")
	if now<due or rider.acted:return
	due=now+.08
	match stage:
		0:
			finger(0,LEFT,true)
			finger(1,RIGHT,true)
			check(b.touch_roles.size()==2 and b._boost_requested132(),"first dual hold")
			due=now+.24
		1:
			sample.boost=rider.boost
			check(rider.boost,"held thumb never reached horse")
			move_finger(0,LEFT+Vector2(0,-98))
			move_finger(1,RIGHT+Vector2(0,65))
			sample.low=b.pointer_height120
			due=now+.70
		2:
			check(b.touch_lean>.6,"lost lean")
			sample.low_tip=b.Model.tip_position(rider).y
			move_finger(1,RIGHT+Vector2(0,-63))
			check(b.pointer_height120<sample.low,"failed to lift aim")
			due=now+.95
		3:
			sample.before=rider.speed
			sample.raised_tip=b.Model.tip_position(rider).y
			check(sample.raised_tip<sample.low_tip-5.0,"physical tip never followed drag")
			move_finger(0,LEFT+Vector2(117,-98))
			check(not b._boost_requested132() and b.touch_lean>.6,"coast lost posture")
			due=now+.75
		4:
			sample.after=rider.speed
			check(not rider.boost,"coast stuck on")
			if sample.before>400.0:check(sample.after<sample.before-25.0,"high-speed coast did not slow the horse")
			move_finger(0,LEFT+Vector2(12,-98))
			check(b._boost_requested132(),"cannot resume boost")
			finger(1,RIGHT+Vector2(0,-63),false)
			sample.held=b.pointer_height120
		5:
			var slot:int=[0,2,1][(current_pass-1)%3]
			var button=b.guard_buttons[slot]
			var point=button.get_global_rect().get_center()
			finger(1,point,true)
			finger(1,point,false)
			sample.guard=button.disabled or b.guard_slot==slot
			check(sample.guard and b.touch_roles.size()==1,"shield tap lost finger")
			check(b._boost_requested132(),"shield tap interrupted gallop")
		6:
			finger(1,RIGHT,true)
			check(is_equal_approx(sample.held,b.pointer_height120),"regrip jumped")
			check(b.touch_roles.size()==2,"could not reacquire")
			due=now+.24
		7:
			move_finger(1,RIGHT+Vector2(0,38))
			sample.pre_merge=b.pointer_height120
			check(sample.pre_merge>sample.held,"return drag lost")
		8:
			if gap>1080:return
			check(is_equal_approx(sample.pre_merge,b.pointer_height120),"merge changed requested height")
			move_finger(1,RIGHT+Vector2(0,14))
			check(b.pointer_height120<sample.pre_merge,"merged camera reversed control")
			sample.merged=true
			sample.gap=gap
			sample.resumed=rider.speed
			check(rider.boost,"gallop interrupted at camera merge")
			finger(1,RIGHT+Vector2(0,14),false)
			finger(0,LEFT,false)
			check(b.touch_roles.is_empty() and not b._boost_requested132(),"release retained boost")
	stage+=1

func run()->void:
	await super.run()
	if process_frame.is_connected(probe):process_frame.disconnect(probe)
	check(completed>0,"no touch match completed")
	check(attempts.any(func(r):return r.merged and r.boost and r.guard),"missing two-thumb merge")
	var f=FileAccess.open(folder+"/thumbs.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"matches":completed,"attempts":attempts}))
	f.close()
	if not failures.is_empty():quit(1)
