extends SceneTree
## Measure the visible sleeve chains in the rider frame after foreshortening.
## Measuring the simulation's two hand anchors alone missed the crossed pose.
const Model=preload("res://scripts/core/joust_match.gd")
const View=preload("res://scripts/visual/rider_view.gd")
var failures=[]
var counts={}
var samples=0
var closest=INF
var min_hands=INF

func _initialize():call_deferred("run")

func fail_if(flag:bool,kind:String,context:Array):
	if not flag:return
	counts[kind]=counts.get(kind,0)+1
	if counts[kind]<=2:failures.append([kind,context])

func sample(view,pose,context):
	var inv=pose.torso_transform.affine_inverse()
	var arms=[]
	for side in ["right","left"]:
		var arm=View._arm_in_space(pose[side],inv)
		view._tailor_arm140(side,arm,inv)
		var shoulder:Vector2=arm.shoulder
		var elbow:Vector2=arm.elbow
		var hand:Vector2=arm.palm140
		fail_if(not hand.is_finite() or not elbow.is_finite(),"nonfinite",context)
		fail_if(elbow.distance_to(shoulder)<14 or elbow.distance_to(hand)<15,"collapsed",context)
		if side=="left":
			fail_if(hand.distance_to(arm.hand)>.01,"shield handle",context)
		else:
			fail_if(absf((arm.hand-hand).cross(arm.shaft140))>.01,"off shaft",context)
		arms.append([shoulder,elbow,hand])
	var gap=INF
	for i in 2:
		for j in 2:
			var pair=Geometry2D.get_closest_points_between_segments(arms[0][i],arms[0][i+1],arms[1][j],arms[1][j+1])
			gap=minf(gap,pair[0].distance_to(pair[1]))
	var hands=arms[0][2].distance_to(arms[1][2])
	min_hands=minf(min_hands,hands)
	closest=minf(closest,gap)
	fail_if(gap<0.1,"crossed",context+[str(arms)])
	fail_if(hands<17.0,"touching gloves",context+[hands])
	fail_if(gap<10.0,"crowded sleeves",context+[gap,str(arms)])
	samples+=1

func run():
	var state=root.get_node("GameState")
	var file=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):file=arg.trim_prefix("--report=")
	if file.is_empty() or FileAccess.file_exists(file) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2)
		return
	var view=View.new()
	for kit in ["tunic_linen139","eng_armor_2"]:
		var equipped=state.default_profile().equipped
		equipped.armor=kit
		var stats=preload("res://scripts/core/catalogue.gd").stats(state.items,equipped)
		var model=Model.new("arena",stats,stats,144)
		for f in model.fighters:
			view.fighter=f
			f.x=0.0
			f.lane_y=0.0
			for lean in [-.72,0.0,.52]:
				for aim in [-.42,-.16,-.08,.12,.28]:
					for g in range(21):
						f.lean=lean
						f.aim=aim
						f.guard=g*.05
						sample(view,View.arm_pose(f),[kit,f.direction,lean,aim,f.guard])
	var static_samples=samples
	var largest_move=0.0
	var previous=[{},{}]
	var dynamic=Model.new("arena",state.player_stats(),state.player_stats(),1144)
	const DT=1.0/120.0
	for tick in 840:
		for i in 2:
			var beat=(floori(tick/90.0)+i)%4
			dynamic.set_controls(i,[-.42,.12,.28,-.08][beat],[.45,0.0,-.72,0.0][beat],tick>335,DT,[0.0,.43,1.0,.43][beat])
		dynamic.step(DT)
		for i in 2:
			var f=dynamic.fighters[i]
			view.fighter=f
			var pose=View.arm_pose(f)
			sample(view,pose,["motion",i,tick,f.guard,f.aim])
			var inv=pose.torso_transform.affine_inverse()
			for side in ["right","left"]:
				var arm=View._arm_in_space(pose[side],inv)
				view._tailor_arm140(side,arm,inv)
				var delta=Vector2(arm.elbow).distance_to(previous[i].get(side,arm.elbow))
				largest_move=maxf(largest_move,delta)
				fail_if(delta>7.0,"elbow jump",[tick,side,i,delta])
				previous[i][side]=arm.elbow
	view.free()
	var result={"static":static_samples,"max_step":largest_move,"samples":samples,"closest":closest,"hands":min_hands,"counts":counts,"failures":failures,"passed":failures.is_empty()}
	FileAccess.open(file,FileAccess.WRITE).store_string(JSON.stringify(result))
	print("ARMS144 ",samples," ",counts," ",closest," ",min_hands)
	quit(0 if failures.is_empty() else 1)
