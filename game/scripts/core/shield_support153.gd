extends RefCounted
## One repeatable defence lesson. The coach never samples the defender.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const KIT={"armor":"eng_armor_2","helmet":"eng_helmet_2","horse":"horse_bay","shield":"eng_shield_5","lance":"lance_ash"}
const LINES=[-.08,-.24,.15]
const SEED=153011
const NAMES=["中路重击","高位来枪","低位来枪"]

static func outcome(hit:Dictionary,result:Dictionary)->String:
	if hit.is_empty():return "来枪未接触骑手或盾牌。\n重试本轮，试着用盾面接住来枪。"
	if hit.zone!="shield":
		var part={"head":"头部","body":"胸部","flank":"腹部"}.get(hit.zone,"身体")
		var guard={"head":"护头","body":"护胸","flank":"护腹"}.get(hit.zone,"防守")
		return "来枪先击中%s，盾牌未能截住枪尖。\n提前切换到%s，留意俯仰时露出的空当。"%[part,guard]
	if hit.get("shield_broke",false):return "盾牌破裂。\n试着用盾缘将枪尖带开，减轻正面冲击。"
	if result.get("player_unseated",false):
		if not hit.get("unseated",false):return "来枪被盾挡住，随后骑手离鞍。\n保持重心，等身体稳住再换防。"
		if float(hit.get("rear_load153",0.0))>.35:return "你在后仰途中接住来枪，盾未破，人却被掀下马。\n重试时提早回正，让重心回到鞍座上方。"
		if float(hit.get("guard_loss153",0.0))>.06:return "盾臂疲劳，换防未稳，受击后落马。\n减少往返移盾，架稳后再承受来枪。"
		return "盾未破，冲击仍使你失去支撑。\n稳住坐姿，试着让来枪沿盾面滑开。"
	if hit.get("ko",false):return "挡住来枪后失去战斗能力。"
	if hit.get("glanced",false):return "来枪沿盾面滑开，你仍坐稳在鞍上。\n换一条来枪，观察盾面角度如何影响卸力。"
	return "盾牌接住了来枪，你保住了鞍位。\n重试同一枪，对比后仰途中与回正后的受力。"

static func kit(items:Array)->Dictionary:
	return Catalogue.stats(items,KIT)

static func begin(model,side:int=0)->void:
	model.single_defence153=true
	model.phase_time=1.25
	for rider in model.fighters:
		# Shortened drill enters mid-approach. Both mounts already ran
		# the missing stretch, so preserve the fixed reference impact.
		rider.stride156=1.0
		rider.x=-rider.direction*1040.0
		rider.prev_x=rider.x
		rider.guard=.43
		rider.guard_target=.43
		model._cache_pose(rider)
	model.fighters[side].acted=true

static func line_for(f:Dictionary,pitch:float)->float:
	return asin(clampf(sin(pitch)-2.0*float(f.lane_y)/Model.lance_input_length122(f),-.99,.99))

static func controls(model,side:int,lean:float,guard:float,dt:float,pitch:float)->void:
	var coach=model.fighters[1-side]
	var student=model.fighters[side]
	model.set_controls(side,line_for(student,-.39),lean,true,dt,guard)
	model.set_controls(1-side,line_for(coach,pitch),.15,true,dt,.43)
