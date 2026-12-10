extends RefCounted
## A preview of this exact replacement in the player's current loadout.
## Descriptions use production fatigue/control functions, never item tiers.
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")

static func direction(before: float, after: float, tolerance: float = .005) -> int:
	var difference = after-before
	if absf(difference)<=tolerance: return 0
	return 1 if difference>0 else -1

static func summarize(items: Array, equipped: Dictionary, item: Dictionary) -> Dictionary:
	var slot = str(item.get("slot",""))
	var current = Catalogue.find(items,str(equipped.get(slot,"")))
	var replacement = equipped.duplicate()
	replacement[slot] = str(item.get("id",""))
	var before = Catalogue.stats(items,equipped)
	var after = Catalogue.stats(items,replacement)
	var rows: Array[String] = []
	var changes: Dictionary = {}
	for key in ["armor","helmet","power","reach","durability","shield_capacity","speed","stability","endurance","caparison_renown"]:
		changes[key] = direction(float(before.get(key,0)),float(after.get(key,0)))
	changes.vision=direction(float(before.get("helmet_vision",1)),float(after.get("helmet_vision",1)))
	changes.fatigue = direction(Condition.drain_rate(before),Condition.drain_rate(after),.05)
	changes.lance_handling = direction(Condition.agility(before)*float(before.get("lance_handling",1)),Condition.agility(after)*float(after.get("lance_handling",1)))
	changes.shield_handling = direction(Condition.agility(before)*float(before.get("shield_handling",1)),Condition.agility(after)*float(after.get("shield_handling",1)))
	changes.loaded_speed = direction(float(before.speed)*Condition.load_speed_factor(before),float(after.speed)*Condition.load_speed_factor(after),.003)
	changes.load = direction(Condition.load_kg(before),Condition.load_kg(after),.01)
	var same = str(current.get("id",""))==str(item.get("id",""))
	var fields={"armor":[["armor","胸甲防护",100]],"helmet":[["helmet","头盔防护",100],["helmet_vision","视野值",100]],"shield":[["shield_capacity","盾耐久",1],["shield_speed","换盾倍率",1]],"horse":[["speed","速度倍率",1],["stability","稳定倍率",1],["endurance","耐力倍率",1]],"lance":[["reach","枪长",1],["lance_handling","调枪倍率",1],["power","冲击倍率",1],["durability","枪耐久",1]],"caparison":[["caparison_renown","额外声望",1]]}
	for field in fields.get(slot,[]):
		if after.has(field[0]):
			rows.append("%s　%.2f → %.2f"%[field[1],float(before.get(field[0],0))*field[2],float(after[field[0]])*field[2]])
	if slot=="crest":rows.append("家族纹章 · 装饰")
	else:
		rows.append("总负重　%.1f → %.1f kg"%[Condition.load_kg(before),Condition.load_kg(after)])
		rows.append("催马消耗　%.1f → %.1f /秒"%[Condition.drain_rate(before),Condition.drain_rate(after)])
	return {"current_name":str(current.get("name","当前同类装备")),"same":same,"lines":rows,"changes":changes,"before":before,"after":after}
