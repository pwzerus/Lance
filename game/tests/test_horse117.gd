extends SceneTree
## Real catalogue equipment and match stepping at normal world coordinates.
## No copied acceleration model, artificial infinite track or live save writes.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const Condition=preload("res://scripts/core/horse_condition.gd")
var failures:Array=[]
var items:Array=[]

func _initialize() -> void:call_deferred("run")

func run() -> void:
	var path="";var all_horses=false;var measured_only=false;var series=false;var first=0;var count=1000;var ordinal=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg=="--all":all_horses=true
		if arg=="--measure-only":measured_only=true
		if arg=="--series":series=true
		if arg.begins_with("--first="):first=maxi(0,int(arg.trim_prefix("--first=")))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,120)
	if path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND")=="" or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	items=Catalogue.load_items()
	var profiles=[];var runs=[]
	for item in items:
		if item.slot!="horse":continue
		for tier in [0,3,5]:
			var stats=loadout(str(item.id),tier)
			var gallop=Model.GALLOP_SPEED*float(stats.speed)*Condition.load_speed_factor(stats)
			var trot=Model.TROT_SPEED*float(stats.speed)*Condition.load_speed_factor(stats)
			var previous_cost=0.0
			for speed in [0.0,trot,(trot+gallop)*.5,gallop,gallop*1.5]:
				var cost=Condition.urged_rate(stats,speed,gallop,trot)
				if not is_finite(cost) or cost<=0.0 or cost>Condition.drain_rate(stats)+.00001 or cost<previous_cost:
					failures.append("Unbounded or reversed urge cost: "+str([item.id,tier,speed,cost]))
				previous_cost=cost
			if absf(Condition.urged_rate(stats,gallop,gallop,trot)-Condition.drain_rate(stats))>.00001:
				failures.append("Full gallop must retain its load/endurance cost: "+str([item.id,tier]))
			profiles.append({"horse":item.id,"name":item.name,"tier":tier,"speed":stats.speed,"stability":stats.stability,
				"endurance":stats.get("endurance",1.0),"load_kg":Condition.load_kg(stats),"capacity_kg":Condition.capacity_kg(stats),
				"drain":Condition.drain_rate(stats),"recovery_cruise":Condition.recovery_rate(stats,Model.TROT_SPEED,Model.GALLOP_SPEED,Model.TROT_SPEED),
				"rest":Condition.rest_rate(stats),"fresh_top_speed":Model.GALLOP_SPEED*float(stats.speed)*Condition.load_speed_factor(stats)})
			if not all_horses and (str(item.id) not in ["horse_bay","horse_courser","horse_steady"] or tier==3):continue
			for policy in (["sustain","late","pulse"] if series else ["sustain","early_coast","late","cruise"]):
				var case_id=ordinal;ordinal+=1
				if case_id<first or case_id>=first+count:continue
				var row=multiple_passes(str(item.id),tier,stats,policy) if series else approach(str(item.id),tier,stats,policy)
				row.case_id=case_id
				runs.append(row)
				if row.unseated:failures.append("Calm approach lost support: "+str([item.id,tier,policy]))
				if not row.reached:failures.append("Approach did not reach contact distance: "+str([item.id,tier,policy]))
				if row.max_speed_step>7:failures.append("Speed discontinuity: "+str([item.id,tier,policy]))
				FileAccess.open(path+".partial",FileAccess.WRITE).store_string(JSON.stringify({"profiles":profiles,"runs":runs,"failures":failures},"\t"))
	if runs.is_empty():failures.append("Requested range contains no cases")
	# Keep tuning targets out of the baseline. Mechanical continuity and
	# valid approaches remain hard failures even when only measuring balance.
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"measure_only":measured_only,"range_first":first,"range_count":count,"total_available":ordinal,"profiles":profiles,"runs":runs,"failures":failures,
		"scope":"Protected headless production match stepping; identical riders and deterministic policy, no contact/AI or player-feel claim."},"\t"))
	print("HORSE117 cases=",runs.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)

func loadout(horse:String,tier:int) -> Dictionary:
	var equipped={"armor":"eng_armor_"+str(tier),"helmet":"eng_helmet_"+str(tier),"shield":"eng_shield_"+str(tier),
		"lance":"lance_ash","horse":horse,"caparison":"caparison_wool"}
	for id in equipped.values():
		if Catalogue.find(items,str(id)).is_empty():failures.append("Missing real equipment: "+str(id))
	return Catalogue.stats(items,equipped)

func approach(horse:String,tier:int,stats:Dictionary,policy:String) -> Dictionary:
	var m=Model.new("arena",stats,stats,11701)
	var elapsed=0.0;var tired=-1.0;var spent=-1.0;var peak=0.0;var peak_delta=0.0;var before=0.0;var urged=0.0;var trace=[]
	var f:Dictionary=m.fighters[0]
	var dt=1.0/60.0
	for tick in range(15*60):
		var distance=absf(float(m.fighters[1].x)-float(f.x))
		var boost=policy=="sustain" or (policy=="early_coast" and elapsed<2.5) or (policy=="late" and distance<2200)
		for index in range(2):
			m.set_controls(index,-.08,0.0,boost,dt,.5)
			m.fighters[index].acted=true
		var charging=m.phase=="charge"
		m.step(dt);m.drain_events()
		if charging:
			elapsed+=dt
			if boost:urged+=dt
			if tired<0 and float(f.stamina)<Condition.TIRED:tired=elapsed
			if spent<0 and float(f.stamina)<=0:spent=elapsed
			peak=maxf(peak,float(f.speed));peak_delta=maxf(peak_delta,absf(float(f.speed)-before));before=float(f.speed)
			if tick%15==0:trace.append({"time":elapsed,"distance":distance,"speed":f.speed,"stamina":f.stamina,"boost":boost})
		if f.unseated or distance<700:break
	return {"horse":horse,"tier":tier,"policy":policy,"seconds":elapsed,"urged_seconds":urged,"tired_at":tired,"spent_at":spent,"peak_speed":peak,
		"speed_at_contact":f.speed,"stamina_at_contact":f.stamina,"max_speed_step":peak_delta,"unseated":f.unseated,
		"reached":absf(float(m.fighters[1].x)-float(f.x))<700,"trace":trace}

func multiple_passes(horse:String,tier:int,stats:Dictionary,policy:String) -> Dictionary:
	# Fixed opposing policy makes early pressure change the meeting point.
	# The real ready/turn/reset code carries stamina between all three passes.
	var m=Model.new("arena",stats,stats,11702)
	var dt=1.0/60.0;var pass_time=0.0;var pass_id=1;var peak_delta=0.0;var unseated=false
	var records=[];var prev=[0.0,0.0];var captured={}
	for tick in range(65*60):
		if m.pass_number!=pass_id:pass_id=m.pass_number;pass_time=0.0;prev=[0.0,0.0]
		var approach_distance=float(m.fighters[1].x)-float(m.fighters[0].x)
		for index in range(2):
			var strategy=policy if index==0 else "late"
			var urging=strategy=="sustain" or (strategy=="late" and approach_distance<2200) or (strategy=="pulse" and (pass_time<2.0 or approach_distance<1500))
			m.set_controls(index,-.08,0.0,urging and approach_distance>0,dt,.5)
			m.fighters[index].acted=true
		var charged=m.phase=="charge"
		m.step(dt);m.drain_events()
		if charged:
			pass_time+=dt
			for index in range(2):
				peak_delta=maxf(peak_delta,absf(float(m.fighters[index].speed)-float(prev[index])))
				prev[index]=m.fighters[index].speed
		if m.phase=="charge" and approach_distance<700 and not captured.has(pass_id):
			captured[pass_id]=true
			records.append({"pass":pass_id,"time":pass_time,"player_speed":m.fighters[0].speed,"opponent_speed":m.fighters[1].speed,
				"player_stamina":m.fighters[0].stamina,"opponent_stamina":m.fighters[1].stamina})
		unseated=unseated or m.fighters[0].unseated or m.fighters[1].unseated
		if m.phase=="ended":break
	return {"horse":horse,"tier":tier,"policy":policy,"opponent_policy":"late","unseated":unseated,"reached":records.size()==3,"max_speed_step":peak_delta,"passes":records}
