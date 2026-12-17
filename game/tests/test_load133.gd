extends SceneTree
## Controlled swept lines through live, settled poses. Only the initial probe
## is prescribed. The impact, joints, horse and release use production code.
const M=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120
var failures=[]
var rows=[]
var coverage=[]
var items=[]
func _initialize():
	call_deferred("run")

func advance(m):
	for i in [0,1]:
		var f=m.fighters[i]
		f.x+=f.speed*f.direction*DT
		f.gait_phase+=TAU*M.Gait.frequency(f.speed)*DT
		M.advance_reaction(f,DT)
		m._advance_body115(i,DT)
	m._consume_seat_exits113()

func pair(dir,guard,speed,heavy,mode):
	# This force envelope is for the original mail/bay combination, not
	# whichever civilian clothing a new save happens to wear.
	var kit={"armor":"mail_basic","helmet":"helm_nasal","horse":"horse_bay","shield":"shield_basic","lance":"lance_ash","crest":"crest_bend","caparison":"caparison_none"}
	var stats=Catalogue.stats(items,kit)
	if heavy:kit.merge({"armor":"eng_armor_5","shield":"eng_shield_5"},true)
	var m=M.new(mode,stats,Catalogue.stats(items,kit),133)
	m.phase="charge"
	m.drain_events()
	for i in [0,1]:
		var f=m.fighters[i]
		f.x=-dir*2200.0 if i==0 else 0.0
		f.lane_y=0.0
		f.direction=dir if i==0 else -dir
		f.speed=speed
		f.gait_moving=true
		f.gait_phase=.5
		f.aim=0.0
		f.guard=guard
		f.lance_stability=1.0
		f.acted=true
		m._ensure_body115(i)
	for i in 84:advance(m)
	return m

func probe(m,y):
	var a=m.fighters[0]
	var b=m.fighters[1]
	# Sweep 240 units at constant relative velocity over a frozen defender.
	var old=a._body_pose115
	a._body_pose115=old.duplicate()
	var ray=Vector2(a.direction,0)
	a._body_pose115.hand=Vector2(b.x,y)-ray*(M.lance_length(a)-60)
	a._body_pose115.lance_aim=0.0
	m._cache_pose(a)
	m._cache_pose(b)
	a.prev_hand-=ray*240
	a.prev_tip-=ray*240
	var hit=m._detect_contact(0,240.0/(a.speed+b.speed))
	a._body_pose115=old
	return hit

func cover(m,guard,heavy):
	var f=m.fighters[1]
	var row={"dir":-f.direction,"guard":guard,"heavy":heavy,"scale":f.stats.shield_scale}
	for zone in ["head","body","flank"]:
		var y=float(f._body_pose115[zone].y)
		var tally={}
		for off in range(-16,17,2):
			var z=probe(m,y+off).get("zone","miss")
			tally[z]=int(tally.get(z,0))+1
		row[zone]=[snappedf(y-M.shield_position(f).y,.1),probe(m,y).get("zone","miss"),tally]
	var chosen="head" if guard>.7 else ("flank" if guard<.2 else "body")
	if row[chosen][1]!="shield" or row[chosen][2].get("shield",0)<13:
		failures.append(["missing intended coverage",row])
	if guard==.43 and (row.flank[1]!="flank" or row.head[1]!="head"):
		failures.append(["middle covers a second centre",row])
	if not heavy and guard==.43 and row.flank[2].get("flank",0)<13:
		failures.append(["chest rim mislabelled waist",row])
	if guard==0.0 and row.body[1]!="body":
		failures.append(["low covers chest",row])
	coverage.append(row)

func impact(m,zone,speed,heavy,mode):
	var f=m.fighters[1]
	var dir=-f.direction
	var y=M.shield_position(f).y if zone=="shield" else f._body_pose115[zone].y
	var event=probe(m,y)
	if event.get("zone","")!=zone:
		failures.append(["intercepted",zone,event.get("zone","none"),mode,dir,heavy])
		return
	var b=m.bodies115[1].body
	var initial_angle=float(b.theta)
	var offset0=M.head_position(f).x-f.x
	m._apply_contact(event)
	var head=0.0
	var turn=0.0
	var release=-1.0
	var flex=0.0
	for tick in 96:
		advance(m)
		if not is_finite(b.theta) or not b.x.is_finite():failures.append("nonfinite");break
		head=maxf(head,absf(M.head_position(f).x-f.x-offset0))
		turn=maxf(turn,absf(angle_difference(initial_angle,b.theta)))
		flex=maxf(flex,absf(b.spine_flex()))
		if m.bodies115[1].detached:release=(tick+1)*DT;break
	if mode=="arena" and f.dead:failures.append("arena death")
	if zone=="flank" and mode=="arena":
		if speed==480 and (event.damage<(50.0 if heavy else 62.0) or event.damage>=95 or turn<deg_to_rad(15)):
			failures.append(["missing displacement or excessive damage",heavy,dir,event.damage,turn])
		if speed==210 and (event.damage>22 or release>=0):failures.append("weak strike became a heavy strike")
		if speed==480 and (release<.055 or release>.8):failures.append("expected measured release after loss of support")
	rows.append({"dir":dir,"zone":zone,"pace":speed,"heavy":heavy,"mode":mode,"hp":f.hp,"damage":event.damage,"power":event.impulse,"effective":event.get("body_load133",0),"turn":rad_to_deg(turn),"head":head,"flex":rad_to_deg(flex),"release":release})

func transmission(dir):
	var received=[]
	for condition in ["braced","neutral","worn"]:
		var m=pair(dir,.43,400.0,true,"arena")
		var f=m.fighters[1]
		if condition=="braced":f.lean=.50
		if condition=="worn":f.shield*=.60
		var event=probe(m,M.shield_position(f).y)
		if event.get("zone")!="shield":failures.append("expected block");return
		m._apply_contact(event)
		received.append(event.seat_impulse)
	if not (received[0]<received[1] and received[1]<received[2]):
		failures.append(["same pressure through every block",dir,received])
	print("shield seat ",dir," ",received)

func run():
	var out=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):out=arg.trim_prefix("--report=")
	if out=="" or FileAccess.file_exists(out) or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	items=root.get_node("GameState").items
	for dir in [1,-1]:
		transmission(dir)
		for heavy in [false,true]:
			for guard in [0.0,.43,1.0]:
				cover(pair(dir,guard,420.0,heavy,"arena"),guard,heavy)
			for zone in ["body","flank","shield"]:
				for pace in [210.0,400.0,480.0]:
					for mode in (["arena","war"] if zone=="flank" else ["arena"]):
						var guard=.43 if zone=="shield" else 1.0
						impact(pair(dir,guard,pace,heavy,mode),zone,pace,heavy,mode)
						await process_frame
	FileAccess.open(out,FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"rows":rows,"coverage":coverage},"\t"))
	quit(0 if failures.is_empty() else 1)
