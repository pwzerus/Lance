extends SceneTree
## Drive a symmetric pair in the two actual lanes. Compare mirrored motion
## before release, then the exact last solved body vs. its new world pose.
const M=preload("res://scripts/core/joust_match.gd")
const Rig=preload("res://scripts/core/rider_rig115.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120
var failures=[]
var rows=[]

func _initialize():call_deferred("run")

func verify_transfer(m,i):
	var rider=m.bodies115[i]
	var f=m.fighters[i]
	var b=rider.body
	var original=b.get_instance_id()
	var velocity=b.pelvis_v
	var momentum=b.omega
	var shared=m.take_body115(i)
	if shared.is_empty():failures.append("missing transfer");return INF
	if original!=shared.body.get_instance_id() or not m.take_body115(i).is_empty():failures.append("replaced or reused body")
	if b.facing!=f.direction or b.ground!=f.lane_y+7.0 or b.pelvis_v!=velocity or b.omega!=momentum:failures.append("state reset")
	var from=shared.current_snapshot
	var to=Rig.body_pose(b,shared.captured)
	var error=0.0
	for key in ["hand","shield_grip","shield_center","head","flank","body","rider_origin"]:
		error=maxf(error,from[key].distance_to(to[key]))
	for j in from.points.size():error=maxf(error,from.points[j].distance_to(to.points[j]))
	for side in ["left","right"]:
		error=maxf(error,from.pose[side].shoulder.distance_to(to.pose[side].shoulder))
	for side in ["near","far"]:
		for key in ["hip","knee","ankle","foot"]:error=maxf(error,from.legs[side][key].distance_to(to.legs[side][key]))
	for j in b.fast_joints115:
		var local=b.pelvis_anchors if j.pelvic else b.anchors
		if not local.values().has(j.local):failures.append("stale solver anchor")
	if error>.02:failures.append(["release discontinuity",i,error])
	b.set_muscles(0,{})
	for k in 3:
		b.step(DT,{})
		if not b.x.is_finite() or not b.pelvis_v.is_finite():failures.append("nonfinite flight")
	return error

func check_pair(zone,load_amount,phase,heavy):
	var gs=root.get_node("GameState")
	var kit=gs.default_profile().equipped
	if heavy:kit.merge({"armor":"eng_armor_5","shield":"eng_shield_5"},true)
	var stats=Catalogue.stats(gs.items,kit)
	var m=M.new("arena",stats,stats,134)
	m.phase="charge"
	for f in m.fighters:
		f.speed=450.0
		f.gait_moving=true
		f.gait_phase=phase
		f.guard=.43
		f.x=-610.0*f.direction
		f.aim=asin(sin(-.08)-2.0*f.lane_y/M.lance_input_length122(f))
		f.acted=true
	var delta_y=m.fighters[1].lane_y-m.fighters[0].lane_y
	if absf(delta_y)<1:failures.append("missing lane separation")
	var release=[-1,-1]
	var transfer=[]
	var gap=0.0
	for tick in 224:
		for i in 2:
			if release[i]>=0:continue
			var f=m.fighters[i]
			var rider=m.bodies115[i]
			if tick==80:
				var pos=rider.snapshot.shield_center if zone=="shield" else rider.snapshot[zone]
				rider.queue_hit({"zone":zone,"position":pos,"impulse":load_amount,"impulse_axis115":Vector2(-f.direction,0)})
			f.x+=f.speed*f.direction*DT
			f.gait_phase+=TAU*M.Gait.frequency(f.speed)*DT
			m._advance_body115(i,DT)
			if f.unseated:release[i]=tick
		var a=m.bodies115[0].snapshot
		var b=m.bodies115[1].snapshot
		if release[0]<0 and release[1]<0:
			for key in ["head","body","flank","hand","shield_center"]:
				gap=maxf(gap,(a[key]*Vector2(-1,1)+Vector2(0,delta_y)).distance_to(b[key]))
		if release[0]>=0 and release[1]>=0:break
	if release[0]>=0 and release[1]>=0:
		var left=m.bodies115[0].body
		var right=m.bodies115[1].body
		var mirror=Vector2(-1,1)
		if (left.pelvis_v*mirror).distance_to(right.pelvis_v)>.001 or absf(left.omega+right.omega)>.001:failures.append("mirrored momentum")
		for j in left.p.size():
			if (left.p[j]*mirror+Vector2(0,delta_y)).distance_to(right.p[j])>.002 or (left.vel[j]*mirror).distance_to(right.vel[j])>.001:
				failures.append(["limb discontinuity",zone,j])
	for i in 2:
		if release[i]>=0:transfer.append(verify_transfer(m,i))
	rows.append({"zone":zone,"impulse":load_amount,"phase":phase,"heavy":heavy,"gap":gap,"release":release,"transfer":transfer})
	if gap>.002 or release[0]!=release[1]:failures.append(["mirror mismatch",rows.back()])
	if release[0]>=0 and (release[0]<80 or load_amount<=15):failures.append(["premature",rows.back()])

func run():
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path=="" or FileAccess.file_exists(path) or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	for heavy in [false,true]:
		for phase in [0.0,1.1,3.6]:
			for case in [["shield",15.0],["shield",54.0],["body",90.0],["flank",108.0]]:
				check_pair(case[0],case[1],phase,heavy)
				await process_frame
	if not rows.any(func(r):return r.release[0]>=80):failures.append("release never tested")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures,"complete":true}))
	quit(0 if failures.is_empty() else 1)
