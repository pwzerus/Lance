extends "test_load133.gd"
## Identical, fully specified reference kit on either side of the starter change.
const REF139 = {"horse":"horse_bay","armor":"mail_basic","helmet":"helm_nasal","shield":"shield_basic","lance":"lance_ash","caparison":"caparison_none","crest":"crest_bend"}
var out139 := ""
var check139 := false

func prepare139() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):out139=arg.trim_prefix("--report=")
		if arg=="--verify139":check139=true
	if out139=="" or FileAccess.file_exists(out139) or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return false
	items=root.get_node("GameState").items
	return true

func finish139():
	var file=FileAccess.open(out139,FileAccess.WRITE)
	if file==null:quit(3);return
	file.store_string(JSON.stringify({"failures":failures,"rows":rows,"coverage":coverage},"\t"))
	file.close()
	print("139 ",rows.size()," samples / ",coverage.size()," controls / ",failures.size()," issues ",failures.slice(0,3))
	quit(0 if failures.is_empty() else 1)

func sweeps139(id:String, dt:float, index:int) -> void:
	var kit=REF139.duplicate()
	kit.shield=id
	var stats=Catalogue.stats(items,kit)
	var m=M.new("arena",stats,stats,139)
	m.phase="charge"
	var f=m.fighters[index]
	f.guard=0.0
	f.guard_target=0.0
	f.speed=420.0
	var before=float(f.get("guard_arm",f.arm))
	var aim=M.lance_angle(f)
	var times=[]
	var reserves=[]
	var high=0.0
	for sweep in 6:
		var t=0.0
		var target=float(1-sweep%2)
		while absf(f.guard-target)>.025 and t<3:
			var prev=float(f.guard)
			m.set_controls(index,aim,0,false,dt,target)
			t+=dt
			high=maxf(high,absf(f.guard-prev)/dt)
		times.append(t)
		reserves.append(f.get("guard_arm",f.arm))
	if check139 and (f.arm<99.9 or reserves[-1]>25.0 or times[1]>times[0]*1.12):
		failures.append(["wrong hand or no exhaustion",id,index,dt,f.arm,times,reserves])
	var left=float(f.get("guard_arm",f.arm))
	for step in roundi(2.0/dt):
		m.set_controls(index,aim,0,false,dt,0.0)
	if check139 and (times[0]>.85 or times[4]<times[0]*1.18 or high>4.0 or times.max()>=2.5 or f.get("guard_arm",f.arm)<left+10.0 or before!=100):
		failures.append(["effort",id,index,dt,times,reserves,high,f.get("guard_arm",f.arm)])
	var rested=float(f.get("guard_arm",f.arm))
	if check139:
		# A broken shield or a paused control sample must never drain reserve.
		var previous=float(f.guard_arm)
		var previous_guard=float(f.guard)
		m.set_controls(index,aim,0,false,0,1.0)
		if f.guard_arm!=previous or f.guard!=previous_guard:failures.append("control moved at zero dt")
		f.shield=0.0
		for tick in 30:m.set_controls(index,aim,0,false,dt,float(tick%2))
		if f.guard_arm<previous or f.guard!=previous_guard:failures.append("phantom shield")
	coverage.append({"id":id,"hz":roundi(1.0/dt),"index":index,"times":times,"arm":reserves,"rested":rested})

func runup139(id:String, heavy:bool, tactic:String):
	var kit=REF139.duplicate()
	kit.horse=id
	if heavy:kit.merge({"armor":"eng_armor_5","shield":"eng_shield_5","helmet":"eng_helmet_5"},true)
	var stats=Catalogue.stats(items,kit)
	var m=M.new("arena",stats,stats,139)
	m.phase="charge"
	m.drain_events()
	var f=m.fighters[0]
	var peak=0.0
	var spent=-1.0
	var min_stamina=100.0
	var contact={}
	var samples=[]
	for step in 1600:
		var distance=absf(m.fighters[1].x-f.x)
		var press=tactic=="held" or (tactic=="late" and distance<1650.0)
		for i in [0,1]:
			m.set_controls(i,0.0,0.0,press,DT,.43)
			m.fighters[i].acted=true
		m.step(DT)
		peak=maxf(peak,f.speed)
		min_stamina=minf(min_stamina,f.stamina)
		if spent<0 and f.stamina<.01:spent=(step+1)*DT
		if step%60==59:samples.append([snappedf(f.speed,.1),snappedf(f.stamina,.1)])
		if contact.is_empty() and distance<M.lance_length(f)+45:
			contact={"time":(step+1)*DT,"speed":f.speed,"remaining":f.stamina}
		if f.x>=m.fighters[1].x or m.phase!="charge":break
	if contact.is_empty():
		failures.append(["no crossing",id,heavy,tactic])
	elif check139 and ((tactic=="held" and (contact.remaining>28 or peak<300)) or (tactic=="late" and (contact.remaining<20 or contact.speed<peak*.93)) or (tactic=="trot" and min_stamina<99)):
		failures.append(["reserve",id,heavy,tactic,contact,peak])
	rows.append({"id":id,"heavy":heavy,"tactic":tactic,"peak":peak,"spent":spent,"min":min_stamina,"contact":contact,"trace":samples})

func run():
	if not prepare139():return
	for id in ["shield_basic","eng_shield_5"]:
		for hz in [30,60,120]:
			for index in [0,1]:sweeps139(id,1.0/hz,index)
	if "--guard-only" in OS.get_cmdline_user_args():
		finish139()
		return
	for item in items:
		if item.slot!="horse":continue
		for heavy in [false,true]:
			for tactic in ["held","late","trot"]:
				runup139(item.id,heavy,tactic)
				await process_frame
	if check139:
		for id in ["horse_bay","horse_donkey"]:
			var held=rows.filter(func(r):return r.id==id and not r.heavy and r.tactic=="held")[0]
			var late=rows.filter(func(r):return r.id==id and not r.heavy and r.tactic=="late")[0]
			if held.contact.remaining>1.0 or late.contact.speed<held.contact.speed*1.25:
				failures.append(["unlimited sprint",id,held.contact,late.contact])
	finish139()
