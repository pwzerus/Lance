class_name EquipmentCatalogue
extends RefCounted

const REGIONS = ["英格兰", "法兰西", "德意志", "意大利"]
const REGION_COLORS = [Color("416f8e"), Color("a75042"), Color("b39758"), Color("598077")]
const ERAS = ["1100–1300", "1300–1400", "1400–1470", "1470–1530", "1530–1600"]
const ERA_NAMES = ["锁甲与纹章", "板片的时代", "钢铁的轮廓", "比武的盛世", "宫廷与工坊"]
const ERA_REQUIREMENTS = [0, 6, 16, 30, 48]
const SLOT_NAMES = {"armor": "胸甲", "helmet": "头盔", "lance": "骑枪", "shield": "盾牌", "horse": "坐骑", "caparison": "马衣", "crest": "家族纹章"}
const HISTORY_FILES = ["res://data/history_v051_en_fr.json","res://data/history_v051_de_it.json"]
const CAPARISON_FILE = "res://data/caparisons_v066.json"
const Spoils161 = preload("res://scripts/core/spoils161.gd")
const CRESTS_FILE = "res://data/crests_v093.json"
const WEIGHTS_FILE = "res://data/equipment_weights_v066.json"
const HORSE_COATS = {"horse_bay":"bay","horse_grey":"grey","horse_chestnut":"flaxen",
	"horse_e1":"grey","horse_e2":"bay","horse_e3":"black","horse_e4":"grey",
	"horse_cob":"flaxen","horse_courser":"black","horse_steady":"grey"}

static func load_items() -> Array:
	var raw = FileAccess.get_file_as_string("res://data/equipment.json")
	var parsed = JSON.parse_string(raw)
	var items: Array = parsed if parsed is Array else []
	var expansion = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment_expansion.json"))
	if expansion is Array:
		for item in expansion:
			var previous = find(items,str(item.id))
			if not previous.is_empty():
				items[items.find(previous)] = item
			else:
				items.append(item)
	items.append({"id":"shield_basic","name":"旧式绘饰盾","slot":"shield","era":0,"price":0,"region":"欧洲共通","stats":{"shield_capacity":95.0,"shield_handling":1.0,"shield_quality":0,"shield_shape":"kite","shield_class":"light","shield_line_tier":1,"shield_kg":2.6,"shield_speed":1.0,"shield_protection":{"leak":.10,"absorb":0.0},"shield_scale":.85},"description":"已有骑手的基础盾牌。","source":"S33 · 游戏改编","historical_note":"旧藏按轻盾一档适配，收藏编号与购买记录保留。"})
	var caparisons = JSON.parse_string(FileAccess.get_file_as_string(CAPARISON_FILE)) if FileAccess.file_exists(CAPARISON_FILE) else null
	if caparisons is Array:
		items.append_array(caparisons)
	# FEEL-093: eight more arms for the crest slot.
	var crests = JSON.parse_string(FileAccess.get_file_as_string(CRESTS_FILE)) if FileAccess.file_exists(CRESTS_FILE) else null
	if crests is Array:
		items.append_array(crests)
	_apply_history(items)
	# Cosmetic awards inherit the existing starter shield, including its collision.
	for key in ["shield_laurel","shield_sun"]:
		var prize = find(items,"shield_basic").duplicate(true)
		prize.id = key
		prize.name = "桂冠纹盾" if key=="shield_laurel" else "日轮纹盾"
		prize.price = 0 if key=="shield_laurel" else 1200
		prize.description = "远征十五胜纪念盾。性能与旧式绘饰盾相同。" if key=="shield_laurel" else "典藏盾纹。性能与旧式绘饰盾相同。"
		prize["award_only"] = key=="shield_laurel"
		items.append(prize)
	for item in items:
		if item.slot in ["lance","shield"] and item.has("quality") and item.region in REGIONS:
			item["family"] = str(item.id).split("_",true,1)[1]
		if item.slot=="shield":
			# Keep the saved item ID. Only presentation metadata is resolved;
			# family heraldry remains a separate stat, independent of slot order.
			item.stats["shield_heraldry"]=str(item.id)
		if item.slot=="horse":
			item.stats["horse_coat"] = HORSE_COATS.get(str(item.id),"bay")
	_apply_weights(items)
	_apply_vision(items)
	Spoils161.append_to(items)
	# These pieces carry explicit cloth weights/vision and original art.
	# Keep old metal IDs (including saved legacy pieces) intact.
	var common = JSON.parse_string(FileAccess.get_file_as_string("res://data/commons139.json"))
	if common is Array and not common.is_empty():
		var bay = find(items,"horse_bay")
		if not bay.is_empty(): bay.price=155
		common.append_array(items)
		return common
	push_error("Missing common equipment")
	return items

## ART-090: helmets restrict sight. stats.helmet_vision (0-1) and
## stats.helmet_slit come from data/helmet_vision_v090.json, keyed by the
## helmet art the item wears (legacy pieces share their matched art). Items
## without art keep full vision.
const VISION_FILE = "res://data/helmet_vision_v090.json"
static func _apply_vision(items: Array) -> void:
	var table = JSON.parse_string(FileAccess.get_file_as_string(VISION_FILE)) if FileAccess.file_exists(VISION_FILE) else null
	if not table is Dictionary:
		return
	for item in items:
		if str(item.slot)!="helmet":
			continue
		var entry: Dictionary = table.get(str(item.stats.get("helmet_art",item.id)),{})
		item.stats["helmet_vision"] = float(entry.get("vision",1.0))
		item.stats["helmet_slit"] = str(entry.get("slit","open"))

## EQUIP-066: every carried item gets a weight in kg (stats.<slot>_kg) from
## data/equipment_weights_v066.json. Body armour and helmets are listed per
## item (museum ranges or labelled estimates); old/legacy pieces use the
## weight of the historical piece their art was matched to, else a material
## default. Shields scale with size (capacity), lances with type and length.
static func _apply_weights(items: Array) -> void:
	var table = JSON.parse_string(FileAccess.get_file_as_string(WEIGHTS_FILE)) if FileAccess.file_exists(WEIGHTS_FILE) else null
	if not table is Dictionary:
		push_error("Missing equipment weights: "+WEIGHTS_FILE)
		return
	for item in items:
		var stats: Dictionary = item.stats
		match str(item.slot):
			"armor":
				var kg = table.armor.get(str(item.id),table.armor.get(str(stats.get("armor_art","")),-1.0))
				if float(kg)<0:
					kg = table.armor._by_material.get(str(stats.get("armor_material","")),7.0+3.6*float(stats.get("armor_tier",0)))
				stats["armor_kg"] = float(kg)
			"helmet":
				var kg = table.helmet.get(str(item.id),table.helmet.get(str(stats.get("helmet_art","")),-1.0))
				stats["helmet_kg"] = float(kg) if float(kg)>=0 else 1.8+.4*float(stats.get("helmet_tier",0))
			"shield":
				stats["shield_kg"] = float(stats.get("shield_kg",snappedf(float(table.shield.base)+float(table.shield.per_capacity)*float(stats.get("shield_capacity",78.0)),.1)))
			"lance":
				var base = float(table.lance.get(str(stats.get("lance_type","standard")),table.lance.standard))
				stats["lance_kg"] = snappedf(base*float(stats.get("reach",247.0))/247.0,.1)

static func _apply_history(items: Array) -> void:
	# Partial overrides preserve owned IDs, prices and existing numerical balance.
	for path in HISTORY_FILES:
		if not FileAccess.file_exists(path):
			continue
		var records = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not records is Array:
			push_error("Invalid equipment history: "+path)
			continue
		for record in records:
			var item = find(items,str(record.get("id","")))
			if item.is_empty():
				push_error("Unknown historical equipment ID: "+str(record.get("id","")))
				continue
			item["progression_era"] = int(item.get("progression_era",item.era))
			for key in record:
				if key=="stats":
					item.stats.merge(record.stats,true)
				elif key not in ["id","slot","price","renown","quality","quality_name"]:
					item[key] = record[key]
			item.stats["armor_art" if item.slot=="armor" else "helmet_art"] = str(record.get("art_id",item.id))
	# Existing starter and old-era purchases remain usable with new matching art.
	# Only shape/period-compatible legacy matches; unmatched old-era pieces
	# retain their existing art instead of silently becoming later imports.
	var aliases = {"mail_eng":"eng_armor_1","mail_fr":"fr_armor_1","mail_de":"de_armor_0","mail_it":"it_armor_1","helm_nasal":"eng_helmet_0","helm_great":"eng_helmet_1","helm_gilt":"fr_helmet_1","armor_e1":"fr_armor_2","helm_e1":"fr_helmet_2","armor_e3":"de_armor_3","helm_e3":"de_helmet_3","armor_e4":"it_armor_5","helm_e4":"it_helmet_5"}
	var starter=find(items,"mail_basic")
	if not starter.is_empty():
		starter.name="束带短袖锁甲"
		starter.description="短袖环甲配窄皮带，侧摆开衩，未披罩袍。"
		starter.stats.armor_art="mail_basic"
	for item_id in aliases:
		var old = find(items,item_id)
		var reference = find(items,aliases[item_id])
		if old.is_empty() or reference.is_empty():
			continue
		var art_key = "armor_art" if old.slot=="armor" else "helmet_art"
		old.stats[art_key] = reference.stats.get(art_key,aliases[item_id])
		old["name"] = str(reference.name).split(" · ")[-1]+"（旧藏）"
		old["shared_form"] = true
		reference["shared_form"] = true
		old["description"] = reference.description
		old["historical_window"] = reference.get("historical_window",ERAS[int(old.era)])
		old["source"] = reference.source
		old["source_url"] = reference.get("source_url","")
		old["manufacture"] = reference.get("manufacture","")
		old["use_context"] = reference.get("use_context","")
		old["historical_note"] = str(reference.historical_note)+" 旧藏沿用原数值，新外观为上述形制改编。"
	for item in items:
		if item.slot in ["armor","helmet"]:
			item["legacy"] = not item.has("art_id")
		if item.slot=="lance":
			if item.has("lance_type") and item.has("quality"):
				var types = {"light":"轻杆骑枪","long":"长杆骑枪","stout":"重杆骑枪"}
				var ranks = ["Ⅰ","Ⅱ","Ⅲ","Ⅳ","Ⅴ","Ⅵ"]
				item.name = "%s · %s %s" % [item.region,types.get(item.lance_type,"骑枪"),ranks[int(item.quality)]]
			item.stats["lance_era"] = int(item.era)
			item.stats["lance_region"] = str(item.region)
			item.stats["lance_style"] = str(item.stats.get("lance_type","standard"))
		elif item.slot=="armor":
			# Cosmetic pattern only: no leg protection, hitbox or stat contribution.
			item.stats["leg_decoration"] = REGIONS.find(str(item.region))+1

# Every owned ID still denotes one wearable paint scheme. The first in
# its family includes the functional item. Later ones only buy the finish.
static func purchase_price(owned: Array, item: Dictionary) -> int:
	if item.has("family"):
		for region in ["eng","fr","de","it"]:
			if region+"_"+item.family in owned:
				return finish_price(item)
	return int(item.price)

static func finish_price(item: Dictionary) -> int:
	return roundi(float(item.price)*.30)

static func migrate_finishes(items: Array, owned: Array) -> int:
	var seen = {}
	var credit = 0
	for id in owned:
		var item = find(items,id)
		if not item.has("family"): continue
		if seen.has(item.family):
			credit += int(item.price)-finish_price(item)
		seen[item.family] = true
	return credit

static func required_renown(item: Dictionary) -> int:
	return maxi(int(item.get("renown",0)),ERA_REQUIREMENTS[unlock_era(item)])

static func unlock_era(item: Dictionary) -> int:
	# Historical display dates may be corrected without silently increasing
	# the price/progression gate of an existing purchasable ID.
	return int(item.get("progression_era",item.era))

static func find(items: Array, item_id: String) -> Dictionary:
	for item in items:
		if item.get("id", "") == item_id:
			return item
	return {}

static func era_for_renown(renown: int) -> int:
	var era = 0
	for i in range(ERA_REQUIREMENTS.size()):
		if renown >= ERA_REQUIREMENTS[i]:
			era = i
	return era

static func stats(items: Array, equipped: Dictionary) -> Dictionary:
	var result = {"armor": 0.10, "helmet": 0.08, "power": 1.0, "speed": 1.0, "stability": 1.0, "endurance": 1.0, "durability": 100.0, "reach": 247.0, "horse_color": "a87950", "armor_tier": 0, "helmet_tier": 0, "heraldry": "bend", "shield_capacity":78.0,"shield_handling":1.0,"lance_handling":1.0,"caparison_style":"none","caparison_kg":0.0}
	for slot in equipped:
		var item = find(items, str(equipped[slot]))
		for key in item.get("stats", {}):
			result[key] = item.stats[key]
	# Table values are final fresh-arm handling multipliers. Compensate the
	# equipped load's agility here instead of applying shield weight twice.
	if result.has("shield_speed"):
		result.shield_handling = float(result.shield_speed)/preload("res://scripts/core/horse_condition.gd").agility(result)
	return result

static func opponent_stats(items: Array, era: int) -> Dictionary:
	var equipment = {"armor":"mail_basic","helmet":"helm_nasal","lance":"lance_ash","horse":"horse_bay","crest":"crest_chevron","shield":"shield_basic"}
	if era > 0:
		for slot in ["armor","helmet","lance","horse"]:
			var prefix = "helm" if slot == "helmet" else slot
			equipment[slot] = "%s_e%d" % [prefix,clampi(era,1,4)]
		# Later-era opponents ride under cloth bearing their own arms.
		equipment["shield"] = "eng_shield_%d" % mini(5,era)
		equipment["caparison"] = "caparison_velvet" if era>=3 else "caparison_wool"
	return stats(items,equipment)
