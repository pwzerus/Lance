extends "test_effort139.gd"
## Probe identical centre lines with real gear. Baseline is the same event
## with only the open-line metadata removed, not a second damage formula.
const HATS=["hat_straw139","hat_cone139","hat_hood139","hat_coif139","helm_nasal","eng_helmet_5"]
const COATS=["tunic_linen139","tunic_wool139","tunic_leather139","tunic_quilt139","mail_basic","eng_armor_5"]

func measure139(zone:String,idx:int,speed:float,variant:String,dir:int=1):
	var kit=REF139.duplicate()
	if zone=="head":kit.helmet=HATS[idx]
	else:kit.armor=COATS[idx]
	var m=M.new("arena",Catalogue.stats(items,REF139),Catalogue.stats(items,kit),139)
	m.phase="charge"
	for i in [0,1]:
		var f=m.fighters[i]
		f.x=-dir*2200.0 if i==0 else 0.0
		f.lane_y=0.0
		f.direction=dir if i==0 else -dir
		f.speed=speed
		f.gait_moving=true
		f.gait_phase=.5
		f.aim=0.0
		f.guard=.43 if variant=="block" else (0.0 if zone=="head" else 1.0)
		f.lance_stability=1.0
		f.acted=true
		m._ensure_body115(i)
	for i in 84:advance(m)
	var target=m.fighters[1]
	var y=target._body_pose115[zone].y
	var event=probe(m,y)
	var actual=event.get("zone","none")
	if actual!=("shield" if variant=="block" else zone):
		failures.append(["first contact",zone,idx,variant,actual])
		return 0.0
	if variant=="baseline":event.erase("trunk_incidence133")
	if variant=="broken":m.fighters[0].broken=true
	if variant=="swing":m.fighters[0].lance_stability=.1
	if variant=="graze":event.trunk_incidence133=.40
	m._apply_contact(event)
	var gain=event.get("exposed_load139",0.0)
	if gain>0 and (actual not in ["body","flank"] or variant!="centre"):
		failures.append(["incorrect bonus",actual,variant,gain])
	if actual=="shield" and (event.damage>12 or target.shield>=target.stats.shield_capacity):failures.append("protection invalid")
	if not is_equal_approx(maxf(0,100-event.damage),target.hp):failures.append("health mismatch")
	rows.append({"requested":zone,"zone":actual,"idx":idx,"variant":variant,"speed":speed,"dir":dir,"gain":gain,"damage":event.damage,"pressure":event.seat_impulse})
	return float(event.damage)

func run():
	if not prepare139():return
	for speed in [320.0,400.0,480.0]:
		var head=0.0
		for zone in ["head","body","flank"]:
			var last=INF
			for idx in 6:
				var damage=measure139(zone,idx,speed,"centre")
				if damage>=last or damage<=0:failures.append(["upgrade ignored",zone,idx,speed,last,damage])
				last=damage
				if idx==4:
					if zone=="head":head=damage
					else:
						var base=measure139(zone,idx,speed,"baseline")
						if damage<1.25*base or damage>=head:failures.append(["direct",zone,speed,base,damage,head])
						var other=measure139(zone,idx,speed,"centre",-1)
						if absf(other-damage)>.1:failures.append(["lane",zone,speed,other,damage])
				await process_frame
		for variant in ["block","broken","swing","graze"]:
			measure139("body",4,speed,variant)
			await process_frame
	finish139()
