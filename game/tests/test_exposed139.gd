extends "test_effort139.gd"
## Repeat the same swept contact at both lane directions. Only the approach
## pose is prescribed, then the live mounted rig runs through seat separation.
var unguarded := false

func trial139(dir:int, pace:float, heavy:bool, lean:float, zone:String, mode:String, offset:float):
	var kit=REF139.duplicate()
	var stats=Catalogue.stats(items,kit)
	if heavy:kit.merge({"armor":"eng_armor_5","helmet":"eng_helmet_5","shield":"eng_shield_5"},true)
	var m=M.new(mode,stats,Catalogue.stats(items,kit),139)
	m.phase="charge"
	m.drain_events()
	for i in [0,1]:
		var f=m.fighters[i]
		f.x=-dir*2200.0 if i==0 else 0.0
		f.lane_y=0.0
		if unguarded and i==1: f.shield=0.0
		f.direction=dir if i==0 else -dir
		f.speed=pace
		f.gait_moving=true
		f.gait_phase=.5
		f.aim=0.0
		f.lean=lean if i==1 else 0
		f.guard=0.0 if zone=="head" or zone=="body" else 1.0
		f.lance_stability=1.0
		f.acted=true
		m._ensure_body115(i)
	for i in 84:advance(m)
	var f=m.fighters[1]
	var event=probe(m,f._body_pose115[zone].y+offset)
	var actual=event.get("zone","miss")
	if actual!=zone:
		coverage.append([dir,pace,heavy,lean,zone,mode,offset,actual])
		return
	m._apply_contact(event)
	var release=-1.0
	for tick in 120:
		advance(m)
		if m.bodies115[1].detached:
			release=(tick+1)*DT
			break
	if not is_finite(f.hp) or (mode=="arena" and f.dead):failures.append(["health",mode,dir,zone])
	if check139 and pace==210.0 and f.ko:failures.append(["slow ko",zone,dir,lean])
	rows.append({"dir":dir,"pace":pace,"heavy":heavy,"lean":lean,"zone":zone,"mode":mode,"offset":offset,"incidence":event.get("trunk_incidence133",event.get("head_incidence",0)),"damage":event.damage,"effective":event.get("body_load133",0),"release":release,"ko":f.ko,"dead":f.dead,"reason":event.ko_reason})

func run():
	if not prepare139():return
	var mode="war" if "--war" in OS.get_cmdline_user_args() else "arena"
	unguarded="--unguarded" in OS.get_cmdline_user_args()
	var offset=0.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--offset="):offset=float(arg.trim_prefix("--offset="))
	for pace in [210.0,320.0,375.0,425.0,480.0]:
		for heavy in [false,true]:
			for lean in [-.45,0.0,.55]:
				for zone in ["head","body","flank"]:
					for dir in [1,-1]:
						trial139(dir,pace,heavy,lean,zone,mode,offset)
					await process_frame
	if rows.size()<90:failures.append("too few direct contacts")
	if check139:
		var totals={"head":0,"trunk":0}
		var falls={"head":0,"trunk":0}
		var left={}
		for r in rows:
			var region="head" if r.zone=="head" else "trunk"
			totals[region]+=1
			falls[region]+=int(r.release>=0)
			var key=str([r.pace,r.heavy,r.lean,r.zone])
			if r.dir==1:left[key]=r
			elif not left.has(key) or absf(r.damage-left[key].damage)>.05 or (r.release>=0)!=(left[key].release>=0):
				failures.append(["side mismatch",key])
		if totals.head<30 or totals.trunk<40:
			failures.append(["incomplete",totals])
		elif offset==0 and (falls.trunk==0 or falls.trunk*totals.head>=falls.head*totals.trunk):
			failures.append(["unseating order",mode,falls,totals])
		if unguarded and offset==0:
			for part in ["body","flank"]:
				var struck=rows.filter(func(r):return r.zone==part)
				var off= struck.filter(func(r):return r.release>=0)
				if struck.size()<40 or off.is_empty() or off.size()*totals.head>=falls.head*struck.size():
					failures.append(["check each zone",mode,part,off.size(),struck.size(),falls])
		print("EXPOSURE139 ",mode," falls ",falls," / ",totals)
	finish139()
