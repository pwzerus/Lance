extends SceneTree
## Exchange side, preserving attacker/defender roles. Track stance,
## projection, contact and physical release as distinct stages.
const M=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120
var gs
var rows=[]
var failures=[]
var path=""
var diagnostic134=false
var different_pose_contacts=[]
func _initialize():call_deferred("run")

func sample(f,rider):
	var b=rider.body
	var d=f.direction
	var off=rider.snapshot.seat_offset
	return [f.speed,f.gait_phase,off.x*d,off.y,b.theta*b.facing,b.pelvis_theta*b.facing,(b.pelvis_v.x*b.facing-f.speed),
		b.pelvis_v.y,f.unsteady,f.seat_strain,f.arm,f.lance_stability]

func play(side,c,heavy):
	var kit=gs.default_profile().equipped
	if heavy:kit.merge({"armor":"eng_armor_5","shield":"eng_shield_5"},true)
	var stats=Catalogue.stats(gs.items,kit)
	var m=M.new("arena",stats,stats,133)
	var a=m.fighters[side]
	var b=m.fighters[1-side]
	var phase=float(c[1])
	if phase>=0:
		a.gait_phase=phase
		b.gait_phase=phase
	var row={"side":side,"id":c[0],"heavy":heavy,"zone":"miss","damage":0,"trace":[],"time":-1}
	var height=0.0
	var when=-1
	if diagnostic134:row["path"]=[]
	for tick in 1750:
		if tick%12==0:height=M.flank_position(b).y if c[2]=="flank" else M.body_position(b).y
		m.set_controls(side,M.aim_for_height122(a,height),.12,c[4],DT,.43)
		b.acted=true
		# Original 133 probe held the same *screen* command in both lanes.
		# Compare with a matched physical elevation for the resting arm.
		var depth=-2.0*float(b.lane_y)/M.lance_input_length122(b)
		var rest=-.67
		if c[5]!=null:rest=asin(sin(c[5])+depth)
		m.set_controls(1-side,rest,0.0,true,DT,c[3])
		m.step(DT)
		if diagnostic134 and tick<=910:
			var base=-2.0*a.lane_y/M.lance_input_length122(a)
			var held=M.hand_position(a)
			var shield=M.shield_position(b)
			var goal=M.tip_position(a)
			row.path.append([tick,height-b.lane_y,held.x*a.direction,held.y-a.lane_y,M.physical_aim134(a.aim,base),a.aim_rate,a.arm,a.lance_stability,
				goal.x*a.direction,goal.y-b.lane_y,shield.x*b.direction,shield.y-b.lane_y,M.shield_angle(b),a.unsteady])
		for hit in m.drain_events():
			if hit.type!="hit" or hit.attacker!=side:continue
			when=tick
			var geo=hit.contact_geometry
			var diff=geo.point-geo.flank
			row.merge({"rest_physical":asin(sin(b.aim)-depth),"tick":tick,"zone":hit.zone,"damage":hit.damage,"a":sample(a,m.bodies115[side]),
				"b":sample(b,m.bodies115[1-side]),"impulse":hit.impulse,"load":hit.body_load133,
				"elevation":hit.combat_elevation,"local":[diff.x*b.direction,diff.y],"broke":hit.shield_broke},true)
		if when>=0 and (tick-when) in [6,14,25,45,75,110]:
			row.trace.append(sample(b,m.bodies115[1-side]))
		if b.unseated:
			row.time=tick-when
			break
		if (when>=0 and tick-when>=115) or m.phase in ["turn","ended"] or m.pass_number>1:break
	row.fall=b.unseated
	if not is_finite(b.hp) or b.dead or when<0:failures.append(["invalid",c[0],side])
	rows.append(row)
	return row

func save(done):
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"complete":done,"failures":failures,"different_pose_contacts":different_pose_contacts}))

func run():
	gs=root.get_node("GameState")
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path=="" or FileAccess.file_exists(path) or not gs.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	diagnostic134="--trace" in args
	var cases=[["live",-1,"flank",.43,true,null],["raised",0,"flank",.43,true,-.40],
		["arm",-1,"flank",.43,true,-.08],["equal",0,"flank",.43,true,-.08],
		["shift",1.1,"flank",.43,true,-.08],["block",0,"body",.43,true,-.08],
		["chest",0,"body",1.0,true,-.08],["weak",0,"flank",1.0,false,-.08]]
	for heavy in [false,true]:
		if heavy and not "--heavy" in args and not diagnostic134:continue
		for c in cases:
			if diagnostic134 and (not heavy or c[0]!="arm"):continue
			if "--quick" in args and c[0] not in ["live","arm"]:continue
			var a=play(0,c,heavy)
			await process_frame
			var b=play(1,c,heavy)
			# All probes require the same release outcome. Only equal physical
			# postures also prescribe the same first contact. Retain the raw
			# screen-angle comparison as a separate, explicit diagnostic.
			var equivalent=c[5]!=null
			if a.zone!=b.zone and not equivalent:different_pose_contacts.append([c[0],heavy,a.zone,b.zone])
			if a.fall!=b.fall or (equivalent and a.zone!=b.zone):
				failures.append(["side mismatch",c[0],heavy,a.fall,b.fall,a.zone,b.zone])
			if equivalent and absf(float(a.get("rest_physical",0))-float(b.get("rest_physical",0)))>.001:
				failures.append(["unmatched resting arm",c[0],heavy])
			save(false)
			await process_frame
	save(true)
	quit(0 if failures.is_empty() else 1)
