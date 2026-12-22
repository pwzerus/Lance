extends SceneTree
const Drill=preload("res://scripts/core/shield_support153.gd")
const Body=preload("res://scripts/visual/rider_body114.gd")
const M=preload("res://scripts/core/joust_match.gd")
const DT=1.0/120
var path=""
var items=[]
var rows=[]
var failures=[]

func _initialize():call_deferred("run")

func attempt(side:int,style:String,pitch:float):
	var stats=Drill.kit(items)
	var m=M.new("arena",stats,stats,Drill.SEED)
	Drill.begin(m,side)
	var f=m.fighters[side]
	var record={"style":style,"side":side,"pitch":pitch,"zone":"miss","hits":0}
	var steps=[]
	var charge=0
	var struck=-1
	for tick in 1100:
		var eta=(absf(m.fighters[0].x-m.fighters[1].x)-330.0)/maxf(1.0,f.speed+m.fighters[1-side].speed)
		var lean=0.
		var guard=.43
		if style=="back":lean=-1.
		if style=="brace":lean=.45
		if style=="late":lean=-1. if eta<.34 else 0.
		if style.begins_with("recover"):
			lean=-1. if eta<.34 else 0.
			if eta<.001*style.substr(7).to_int():lean=.45
		if style=="reset":lean=-1. if eta<.34 and eta>=.20 else 0.
		if style=="lower":guard=0.
		if style=="high":guard=1.
		if style=="edge":lean=-.45
		if style=="chase":guard=(1. if int(charge/42)%2==0 else 0.) if eta>.10 else .43
		if style=="weary":guard=(1. if int(charge/42)%2==0 else 0.) if eta>.17 else .43
		if style=="still":guard=(1. if int(charge/42)%2==0 else 0.) if eta>.32 else .43
		if style.begins_with("save"):lean=.45 if eta<.001*style.substr(4).to_int() else -1.
		if style=="rock":lean=1. if int(charge/54)%2==0 else -1.
		if style=="swap":guard=1. if eta>.18 else .43
		if style=="tired":guard=(1. if int(charge/42)%2==0 else 0.) if eta>.26 else .43
		if m.phase=="charge":charge+=1
		Drill.controls(m,side,lean,guard,DT,pitch)
		if style=="slow":
			for rider in m.fighters:rider.boost=false
		m.step(DT)
		for e in m.drain_events():
			if e.type=="hit":
				struck=tick
				record.hits+=1
				record.merge({"zone":e.zone,"tick":tick,"angle":e.get("combat_elevation",0),"region":e.get("shield_region",""),"transfer":e.get("shield_transfer",0),"impulse":e.impulse,"load":e.get("body_load133",0),"arm":f.guard_arm,"lean":f.lean,"rate":f.lean_velocity,"unstable":f.unsteady,"hp":f.hp,"shield":f.shield,"guard":f.guard,"speed":e.speed,"stress":e.get("support_stress153",0),"omega":m.bodies115[side].body.omega*m.bodies115[side].body.facing,"offset":f.seat_offset,"guard_rate":f.guard_rate},true)
				record["loss"]=e.get("guard_loss153",0.0)
				record["stress_rear"]=e.get("rear_load153",0.0)
				record["id"]=str(rows.size()+1)
				record["shield_angle"]=M.shield_angle(f)
				record["eccentricity"]=e.get("eccentricity",0.0)
				record["absorbed"]=e.get("shield_supported134",0.0)
				record["seat_impulse"]=e.get("seat_impulse",0.0)
				record["glanced"]=e.get("glanced",false)
				record["shield_broke"]=e.get("shield_broke",false)
				if float(record.load)>float(record.seat_impulse)+.001:failures.append("impulse counted twice")
			if e.type=="unseat":
				record.exit_tick=tick
				if e.damage!=0.0 or e.points!=0:failures.append("repeat settlement")
		if charge>0 and (eta<.85 or struck>=0):
			var r=m.bodies115[side]
			var elbow=r.body.p[Body.ELBOW_L]
			var upper=elbow-r.body.end_position("shoulder_l")
			var forearm=r.body.p[Body.HAND_L]-elbow
			steps.append([tick,lean,guard,f.lean,f.lean_velocity,f.guard_rate,f.seat_offset,f.seat_support,r.unsupported_time,f.speed,f.stamina,r.body.support_contacts115.keys(),r.body.omega*r.body.facing,r.body.down_axis().x*r.body.facing,f.guard,f.guard_arm,f.gait_phase,absf(upper.angle_to(forearm)),M.shield_angle(f)])
		if f.unseated or (struck>=0 and tick-struck>180 and not m.bodies115[side].impact_unrecovered) or m.phase!="charge" and charge>0:break
	record.fell=f.unseated
	if record.hits>1:failures.append("duplicate")
	if side==1:
		var other=rows.back()
		if other.fell!=record.fell or other.zone!=record.zone or absf(float(other.get("load",0))-float(record.get("load",0)))>.1:
			failures.append("asymmetric "+style+str(pitch))
	if is_equal_approx(pitch,-.08) and style in ["calm","late","recover200","recover100","reset","swap","weary","still"]:
		if record.zone!="shield" or record.shield<=0 or record.fell!=(style=="late"):
			failures.append("lost counterplay "+style)
		if style in ["still","swap"] and record.loss!=0:failures.append("penalized set or fresh arm")
		if style=="weary" and record.loss<=0:failures.append("no arm response")
	if style=="slow" and (record.fell or record.zone!="shield"):failures.append("slow block failed")
	if is_equal_approx(pitch,Drill.LINES[1]):
		if style=="calm" and record.zone!="head":failures.append("middle covered head")
		if style=="high" and record.zone!="shield":failures.append("high guard missed")
	if is_equal_approx(pitch,Drill.LINES[2]):
		if style=="calm" and record.zone!="flank":failures.append("middle covered abdomen")
		if style=="lower" and record.zone!="shield":failures.append("low guard missed")
	rows.append(record)
	FileAccess.open(path+"."+str(rows.size()),FileAccess.WRITE).store_string(JSON.stringify(steps))
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures,"seed":Drill.SEED,"kit":Drill.KIT,"dt":DT,
		"mode":"arena","version":ProjectSettings.get_setting("application/config/version"),"stats":stats,
		"trace":["tick","input_lean","input_guard","lean","lean_rate","guard_rate","offset","support","unsupported_s","speed","stamina","contacts","omega","back_tilt","guard","arm","phase","elbow_flexion_rad","shield_angle_rad"]}))

func run():
	var args=OS.get_cmdline_user_args()
	var styles="calm,late,recover200,recover100,reset,save400,swap,weary,still,rock,brace,slow,back"
	var pitches="-.08"
	for arg in args:
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--styles="):styles=arg.trim_prefix("--styles=")
		if arg.begins_with("--pitches="):pitches=arg.trim_prefix("--pitches=")
	if not root.get_node("GameState").save_path.contains("qa_") or path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2)
		return
	items=root.get_node("GameState").items
	for number in pitches.split(","):
		for style in styles.split(","):
			for side in (2 if args.has("--mirror") else 1):
				attempt(side,style,number.to_float())
				await process_frame
	print("SWEEP153 ",rows.size()," issues ",failures)
	quit(0 if failures.is_empty() else 1)
