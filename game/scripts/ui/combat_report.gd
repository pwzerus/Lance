extends RefCounted
## Presentation only: explanations come from resolved contacts, never guessed
## from a sprite overlap or the opponent's intended target.
const ZONES = {"head":"头盔 / 头部","body":"胸甲","flank":"腰腹","shield":"盾牌"}
const CAUSES = {"fatal":"致命伤","health":"伤势过重，无法继续","unconscious":"失去意识，无法继续","impact":"重击导致离鞍","balance":"受击后失去鞍座支撑","seat":"持续失衡，失去鞍座支撑","slip":"失去意识后滑离鞍座"}
const ContactCues = preload("res://scripts/visual/combat_cues.gd")

static func summarize(events: Array, mode: String = "arena", detailed: bool = false) -> String:
	if not detailed:
		# Resolve the whole exchange before wording its outcome. Simultaneous
		# knockouts cannot be described using whichever hit was listed first.
		var eliminated={}
		var fallen={}
		var dead={}
		for event in events:
			if event.get("dead",false): dead[int(event.defender)]=true
			if event.get("ko",false) or event.get("dead",false): eliminated[int(event.defender)]=true
			if event.get("unseated",event.get("ko",false)): fallen[int(event.defender)]=true
		if eliminated.size()==2:
			if dead.size()==2: return "双方阵亡。"
			if fallen.size()==2:
				if dead.has(0): return "双方落马，你阵亡。"
				if dead.has(1): return "双方落马，对手阵亡。"
				return "双方落马。"
			if dead.has(0): return "你阵亡，对手也已失去战斗能力。"
			if dead.has(1): return "对手阵亡，你也已失去战斗能力。"
			if fallen.has(0): return "你落马，对手伤重退赛。"
			if fallen.has(1): return "对手落马，你伤重退赛。"
			return "双方均已失去战斗能力。"
		if not eliminated.is_empty():
			var defender = 0 if eliminated.has(0) else 1
			for index in range(events.size()-1,-1,-1):
				var hit: Dictionary = events[index]
				if int(hit.get("defender",-1))==defender and (hit.get("ko",false) or hit.get("dead",false)):
					return _terminal_cause(hit)
		# Breaking a shield no longer implies an immediate scripted ejection.
		# Keep the resolved material outcome visible while both bodies stay seated.
		var broken={}
		for event in events:
			if event.get("shield_broke",false):broken[int(event.get("defender",-1))]=true
		if broken.has(0) and broken.has(1):return "双方盾牌均被击破，骑手仍在马上。"
		if broken.has(0):return "你的盾牌被击破，仍保持骑乘。"
		if broken.has(1):return "对手的盾牌被击破，仍保持骑乘。"
		return "双方均未接触骑手或盾牌。" if events.is_empty() else "双方仍在马上，按本场规则比较结果。"
	var latest: Dictionary = {}
	for event in events:
		if event.get("type","")=="unseat":continue
		if int(event.get("attacker",-1)) in [0,1]: latest[int(event.attacker)] = event
	var lines: Array[String] = []
	for attacker in range(2):
		var prefix = "你的最后一击" if attacker==0 else "对手的最后一击"
		if not latest.has(attacker):
			lines.append(prefix+"：未接触骑手或盾牌")
			continue
		var hit: Dictionary = latest[attacker]
		var note = "擦偏" if hit.get("glanced",false) else "盾牌承受冲击"
		if hit.zone!="shield" and not hit.get("glanced",false):
			if mode=="war":
				note = "骑手受创" if float(hit.get("damage",0.0))>0.0 else "护具抵挡"
				if hit.zone=="head" and float(hit.get("head_load_added",0.0))>0.0 and not hit.get("dead",false):
					note = "头部伤势累积"
			else:
				note = "实击" if hit.get("attaint",false) else "护甲化解"
		if hit.get("broke",false):
			note += " · 断枪"
		if hit.get("shield_broke",false): note += " · 盾已破损"
		if hit.has("knacks164"):
			for key in hit.knacks164: note += " · "+preload("res://scripts/core/expedition131.gd").card(key)[0]
		# War is decided by rider outcomes, never tournament points. Keep its
		# result explanation consistent even though shared events carry points.
		if mode=="arena":
			note += " · +%d 分" % int(hit.points) if int(hit.get("points",0))>0 else " · 未计分"
		var line = "%s：%s · %s" % [prefix,ContactCues.contact_name(hit),note]
		if detailed:
			line += "\n  骑手损伤 %d · 平衡余量 %d · 自身速度系数 ×%.2f" % [roundi(hit.damage),roundi(hit.balance_left),float(hit.get("drive",1.0))]
		lines.append(line)
	var cause = ""
	for event in events:
		if event.get("ko",false):
			var who = "你" if int(event.defender)==0 else "对手"
			var outcome = "阵亡" if event.get("dead",false) else ("落马" if event.get("unseated",true) else "失去战斗能力")
			cause += ("；" if not cause.is_empty() else "")+who+outcome+"："+CAUSES.get(event.get("ko_reason",""),"无法继续")
			# FEEL-094: say when flailing made the fall easier.
			if float(event.get("unsteady",0.0))>=.25 and str(event.get("ko_reason","")) in ["impact","balance"]:
				cause += "（受击时重心不稳 %d%%）" % roundi(float(event.unsteady)*100)
	if not cause.is_empty():
		lines.append(cause)
	elif latest.has(1) and float(latest[1].get("unsteady",0.0))>=.35:
		lines.append("接触前减少大幅扭身和挥枪，保持鞍座支撑。")
	elif latest.has(0) and float(latest[0].get("support",1.0))<.70:
		lines.append("接触前稳住枪尖，使冲击充分传递。")
	elif latest.has(0) and latest[0].zone=="shield":
		lines.append("观察对手盾位，瞄准未受保护的部位。")
	else:
		lines.append("马匹疲劳时松开催马，并提前调整枪盾位置。")
	return "\n".join(lines)

static func _terminal_cause(hit: Dictionary) -> String:
	var who = "你" if int(hit.get("defender",-1))==0 else "对手"
	var zone = str(hit.get("zone",""))
	var part = {"head":"头部","body":"胸部","flank":"腰腹","shield":"盾牌"}.get(zone,"身体")
	var cause = str(hit.get("ko_reason",""))
	if hit.get("dead",false):
		if zone=="seat":return who+"阵亡后滑离鞍座，实战结束。"
		if zone=="shield":return who+"持盾受击后阵亡，实战结束。"
		return who+"伤势致命，实战结束。" if cause=="health" else who+"的"+part+"承受致命伤，实战结束。"
	if not hit.get("unseated",hit.get("ko",false)):
		return who+"昏厥，失去战斗能力。" if cause=="unconscious" else who+"累积伤势过重，无法继续比赛。"
	if cause=="seat": return who+"持续失衡，失去鞍座支撑后落马。"
	if cause=="slip": return who+"失去意识后滑离鞍座。"
	if zone=="lance":return who+"持枪承受反冲，失去鞍座支撑而落马。"
	if zone=="shield":
		if hit.get("shield_broke",false):return who+"的盾牌被击破，随后失去鞍座支撑而落马。"
		if float(hit.get("rear_load153",0.0))>.35:return who+"在后仰途中挡住来枪，盾未破，仍因冲击落马。"
		if float(hit.get("guard_loss153",0.0))>.06:return who+"换盾未稳，盾臂疲劳，受冲击后落马。"
		return who+"虽用盾挡住来枪，仍被冲击掀下马。" if cause=="impact" else who+"持盾承压后失去平衡，落马出局。"
	if cause=="impact": return who+"的"+part+"遭重击，被掀下马。"
	if cause=="balance": return who+"的"+part+"受击后失去平衡，落马出局。"
	# Archived pre-113 contacts may combine health exhaustion and a real
	# fall without separate flags. Preserve their recorded injury cause;
	# this wording does not introduce an HP-based launch into current rules.
	if cause=="health": return who+"累积伤势过重，失去支撑后落马。"
	return who+"落马出局。"

static func review_cause120(events:Array,mode:String="arena")->String:
	# Both riders can fall from the same exchange. Keep each recorded cause
	# instead of losing it in the short "both unhorsed" result heading.
	var last_fall={}
	for event in events:
		if event.get("type","")=="unseat" and int(event.get("defender",-1)) in [0,1]:last_fall[int(event.defender)]=event
	if last_fall.is_empty():
		if not events.any(func(event):return event.get("dead",false) or event.get("ko",false)):
			return "三轮仍在马上：竞技场先比较得分，同分再比较伤势。" if mode=="arena" else "三轮后双方仍能战斗：实战比较双方累积伤势。"
		return summarize(events,mode)
	var lines=PackedStringArray()
	for side in range(2):
		if not last_fall.has(side):continue
		var event:Dictionary=last_fall[side]
		var line=_terminal_cause(event)
		if float(event.get("defender_hp_after",0))>=60:line+=" 血量尚多，但鞍座支撑已经失去。"
		lines.append(line)
	return "\n".join(lines)

# Use the existing single advice line. Only refer to an actual strike,
# not a later slip, an opponent's reserve or fatigue after the finish.
static func effort_advice139(events:Array) -> String:
	var spent=0
	for i in range(events.size()-1,-1,-1):
		var hit:Dictionary=events[i]
		if hit.get("type","")!="hit":continue
		var round_id=int(hit.get("pass",0))
		if round_id<=0:continue
		if int(hit.get("attacker",-1))==0 and spent==0 and float(hit.get("mount_at_contact139",100.0))<1.0:
			spent=round_id
		if int(hit.get("defender",-1))!=0 or not hit.get("guard_moving139",false):continue
		if float(hit.get("guard_arm_at_contact139",100.0))>=35.0 or hit.get("zone","") not in ["head","body","flank"]:continue
		if hit.get("glanced",false) or float(hit.get("damage",0.0))<=0:continue
		return "第 %d 轮受击时，盾臂疲劳，移盾较慢。保持盾位片刻可恢复臂力。"%round_id
	if spent>0:return "第 %d 轮接触时，马力已耗尽。途中松开催马，接近对手时再冲刺。"%spent
	return ""

static func next_action(events: Array, mouse_only: bool = false, result: Dictionary = {}) -> String:
	# Explain resolved contacts across the match. The final contact need not
	# account for most of the injury, and a shield contact is not a flesh hit.
	var effort_tip=effort_advice139(events)
	if int(result.get("winner",-1))==0:
		if not effort_tip.is_empty():return effort_tip
		for i in range(events.size()-1,-1,-1):
			var hit:Dictionary=events[i]
			if int(hit.get("defender",-1))==1 and (hit.get("ko",false) or hit.get("type","")=="unseat"):
				return _terminal_cause(hit)
		if result.get("reason","")=="score":
			return "三轮结束，你以 %d 比 %d 的得分获胜。"%[result.player_score,result.enemy_score]
		if result.has("enemy_hp") and result.get("reason","")!="terminal":
			return "双方仍在马上，你的累计伤势较轻。"
	var injury = {"head":0.0,"body":0.0,"flank":0.0}
	var shield_load = 0.0
	var unstable_fall = false
	var lost_seat_without_hit = false
	var weapon_recoil_fall = false
	var healthy_fall = false
	var outgoing = 0
	var shields = 0
	var glances = 0
	var touches = 0
	var opponent_breaks = 0
	var shield_contact_received122 = false
	var outgoing_hits122 = 0
	for event in events:
		var zone = str(event.get("zone",""))
		# A fall can repeat the last impact attribution. Only real hit events
		# support this observation; array order does not establish who hit first.
		if event.get("type","")=="hit":
			if int(event.get("attacker",-1))==0:outgoing_hits122+=1
			if int(event.get("attacker",-1))==1 and int(event.get("defender",-1))==0 and zone=="shield" and float(event.get("impulse",0.0))>0.0:
				shield_contact_received122=true
		if int(event.get("attacker",-1))==1 and zone=="shield" and event.get("broke",false) and not event.get("glanced",false): opponent_breaks+=1
		if int(event.get("defender",-1))==0:
			if event.get("type","")=="unseat":
				weapon_recoil_fall=weapon_recoil_fall or zone=="lance"
				healthy_fall=healthy_fall or float(event.get("defender_hp_after",0))>=60
			if event.get("ko_reason","")=="seat": lost_seat_without_hit=true
			if injury.has(zone): injury[zone]+=maxf(0,float(event.get("damage",0)))
			if zone=="shield": shield_load+=maxf(0,float(event.get("impulse",0)))
			if event.get("ko",false) and zone=="shield": shield_load+=100
			if event.get("ko",false) and str(event.get("ko_reason","")) in ["impact","balance"] and float(event.get("unsteady",0))>=.25: unstable_fall=true
		if int(event.get("attacker",-1))==0 and event.get("type","")!="unseat":
			outgoing+=1
			if zone=="shield": shields+=1
			if event.get("glanced",false): glances+=1
			elif zone!="shield" and not event.get("attaint",false): touches+=1
	if int(result.get("winner",-1))==1 and str(result.get("reason",""))=="score":
		if glances>0: return "擦过不计分，断枪也不加分；提前稳住枪尖，争取实击。"
		if touches>0: return "轻触基础只计1分；稳住枪与冲速，争取有效实击。"
		if opponent_breaks>0: return "对手有盾击断枪加分；稳住自己的枪，争取有效实击。"
	if lost_seat_without_hit:
		return "持续失衡：减少大幅急摆，出现失稳提示时及时回正身体。"
	if unstable_fall:
		return "受击时重心不稳：提前调好枪盾，"+("滚轮向上前倾支撑。" if mouse_only else "按住 W 前倾支撑。")
	if weapon_recoil_fall:return "持枪反冲后离鞍：提前回正并稍前倾支撑，接触时避免大幅挥枪。"
	if shield_contact_received122 and outgoing_hits122==0 and injury.head+injury.body+injury.flank<=0.0:
		return "本场你的盾牌受击，枪尖未碰到对手。\n受击可能带偏枪线；提前前倾，留时间稳枪。"
	if healthy_fall:return "血量尚多也会失去鞍座支撑。提前前倾支撑，接触前减少急摆枪盾。"
	if not effort_tip.is_empty():return effort_tip
	var most = "head"
	for zone in ["body","flank"]:
		if injury[zone]>injury[most]: most=zone
	if injury[most]>0:
		return {"head":"头部受创最多：看清来枪，提前把盾抬高护头。","body":"胸部受创最多：提前用盾护胸，接触前稳住姿势。","flank":"腰腹受创最多：留意低枪，提前把盾放低护住腰腹。"}[most]
	if shield_load>0: return "盾牌挡住了来枪，但冲击仍会传给骑手；提前前倾支撑。"
	if outgoing==0: return "这场没有击中对手：先在练习场熟悉枪尖与目标的位置。"
	if glances*2>=outgoing: return "多次擦过：接触前稳住枪尖，避免临近时大幅甩枪。"
	if shields*2>=outgoing: return "来枪多被盾挡住：观察对手换盾，瞄准露出的部位。"
	return "保留这次有效命中的时机，下一场仍要留意对手来枪。"

