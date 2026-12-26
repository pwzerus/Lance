extends RefCounted
## WAGER-161. One named keepsake per rival. Each copies an existing item and
## trades a little of one trait for another. None of them is sold.
const TROPHIES = {
	5:{"id":"trophy161_gale","base":"fr_lance_light_2","name":"疾风轻枪","trait":"转枪更快，伤害略低","scale":{"lance_handling":1.06,"power":.97}},
	10:{"id":"trophy161_hawk","base":"it_helmet_2","name":"灰鹰盔","trait":"护头更好，也更重","scale":{"helmet":1.08,"helmet_kg":1.15}},
	20:{"id":"trophy161_tower","base":"eng_armor_4","name":"铁塔胸甲","trait":"护身更好，也更重","scale":{"armor":1.06,"armor_kg":1.12}},
	30:{"id":"trophy161_shadow","base":"de_lance_long_2","name":"长影枪","trait":"比同级长枪更远，转枪更慢","scale":{"reach":1.04,"lance_handling":.95}},
	40:{"id":"trophy161_wall","base":"eng_shield_5","name":"铁壁盾","trait":"更耐打，举起更慢","scale":{"shield_capacity":1.10,"shield_speed":.95}},
	50:{"id":"trophy161_gold","base":"it_lance_light_5","name":"金枪","trait":"伤害更高，枪杆更脆","scale":{"power":1.03,"durability":.88}},
	60:{"id":"trophy161_hammer","base":"eng_lance_stout_5","name":"重锤枪","trait":"伤害更高，转枪更慢","scale":{"power":1.03,"lance_handling":.95}},
	70:{"id":"trophy165_bridge","base":"horse_courser","name":"银桥快马","trait":"跑得更快，耐力更差","scale":{"speed":1.02,"endurance":.94}},
	80:{"id":"trophy161_laurel","base":"de_helmet_5","name":"黑岩桂冠盔","trait":"护头更好，也更重","scale":{"helmet":1.06,"helmet_kg":1.15}},
	90:{"id":"trophy167_gate","base":"it_shield_5","name":"城门盾","trait":"举起更快，没那么耐打","scale":{"shield_speed":1.08,"shield_capacity":.90}},
	100:{"id":"trophy167_meteor","base":"horse_e4","name":"流星快马","trait":"跑得更快，没那么稳","scale":{"speed":1.03,"stability":.97}},
	110:{"id":"trophy167_rock","base":"fr_lance_stout_5","name":"磐石重枪","trait":"伤害更高，枪杆更脆","scale":{"power":1.04,"durability":.90}},
	120:{"id":"trophy167_stone","base":"de_armor_5","name":"青石甲","trait":"更轻，护身略差","scale":{"armor_kg":.85,"armor":.95}},
	130:{"id":"trophy167_crownless","base":"it_helmet_5","name":"摘冠盔","trait":"看得更清楚，护头略差","scale":{"helmet_vision":1.10,"helmet":.95}},
	140:{"id":"trophy167_tortoise","base":"horse_steady","name":"不倦的老马","trait":"耐力更好，跑得更慢","scale":{"endurance":1.08,"speed":.97}},
	150:{"id":"trophy167_phantom","base":"fr_lance_light_5","name":"幻影轻枪","trait":"转枪更快，枪略短","scale":{"lance_handling":1.06,"reach":.98}},
	160:{"id":"trophy167_pine","base":"de_lance_long_5","name":"孤松长枪","trait":"枪更长，伤害略低","scale":{"reach":1.03,"power":.97}},
	170:{"id":"trophy167_feather","base":"it_shield_4","name":"黑羽轻盾","trait":"更耐打，举起更慢","scale":{"shield_capacity":1.20,"shield_speed":.96}},
	180:{"id":"trophy167_bear","base":"eng_helmet_5","name":"巨熊盔","trait":"护头更好，也更重","scale":{"helmet":1.06,"helmet_kg":1.15}},
	190:{"id":"trophy167_raven","base":"fr_armor_5","name":"渡鸦甲","trait":"护身更好，也更重","scale":{"armor":1.05,"armor_kg":1.12}},
	200:{"id":"trophy167_laurel","base":"eng_lance_long_5","name":"桂冠之枪","trait":"伤害更高，枪杆更脆","scale":{"power":1.05,"durability":.86}}
}
# RIVAL-165. These two riders left the register. Whoever won their keepsakes
# keeps them; nobody else is shown them.
const RETIRED = {
	18:{"id":"trophy161_fox","base":"it_shield_2","name":"狐影盾","trait":"换位更快，更易碎","scale":{"shield_speed":1.06,"shield_capacity":.90}},
	39:{"id":"trophy161_raider","base":"horse_e3","name":"断喉的战马","trait":"跑得更快，耐力更差","scale":{"speed":1.02,"endurance":.94}}
}

static func append_to(items: Array) -> void:
	var all = TROPHIES.merged(RETIRED)
	for number in all:
		var spec: Dictionary = all[number]
		var base = {}
		for item in items:
			if item.get("id","")==spec.base:
				base = item
				break
		if base.is_empty():
			push_error("Missing trophy base: "+str(spec.base))
			continue
		var prize: Dictionary = base.duplicate(true)
		# A keepsake is one object, not one of four regional finishes.
		prize.erase("family")
		prize.erase("shared_form")
		prize.id = spec.id
		prize.name = spec.name
		prize.description = "%s。宿敌信物。" % spec.trait
		prize["historical_note"] = "形制同%s。信物与特性为游戏设定，不对应具体文物。" % str(base.name)
		prize["award_only"] = true
		prize["trophy161"] = number
		for key in spec.scale:
			if not prize.stats.has(key): push_error("Trophy trait missing: %s %s" % [spec.id,key])
			prize.stats[key] = snappedf(float(prize.stats.get(key,1.0))*float(spec.scale[key]),.001)
		items.append(prize)
