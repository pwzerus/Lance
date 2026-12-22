extends RefCounted
## The workshop changes only the slots it names. Prices and ownership always
## come from the active save. A quote carries no authority to grant inventory.
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")
const KITS = {
	"courier":["hat_courier158","coat_courier158"],
	"dyer":["hat_dyer158","coat_dyer158"],
	"scout":["hat_scout158","coat_scout158"],
	"scale":["hat_scale158","coat_scale158"],
	"falcon":["hat_falcon158","coat_falcon158"],
	"dawn":["hat_dawn158","coat_dawn158"],
	"ride": ["horse_bay"],
	"padded": ["hat_coif139","tunic_quilt139"],
	"light": ["hat_cone139","tunic_wool139"],
	"leather": ["hat_hood139","tunic_leather139"]
}

static func quote(items: Array, profile: Dictionary, key: String, preview_only: bool=false) -> Dictionary:
	if not KITS.has(key):return {}
	var equipped: Dictionary = profile.equipped.duplicate()
	var price := 0
	var required := 0
	var missing: Array[String] = []
	var names: Array[String] = []
	var slots := {}
	for id in KITS[key]:
		var item := Catalogue.find(items,id)
		if item.is_empty() or item.get("legacy",false) or item.get("award_only",false):return {}
		if item.slot not in ["horse","helmet","armor"] or slots.has(item.slot):return {}
		required=maxi(required,Catalogue.required_renown(item))
		if not preview_only and int(profile.renown)<required:return {}
		slots[item.slot]=true
		equipped[item.slot]=id
		names.append(item.name)
		if id not in profile.owned:
			var cost := Catalogue.purchase_price(profile.owned,item)
			if cost<0:return {}
			price+=cost
			missing.append(id)
	return {"required":required,"locked":int(profile.renown)<required,"key":key,"equipment":equipped,"price":price,"missing":missing,"names":names,
		"same":equipped==profile.equipped and missing.is_empty(),
		"before":Catalogue.stats(items,profile.equipped),"after":Catalogue.stats(items,equipped)}

static func numbers(stats: Dictionary, mount: bool=false) -> Array:
	# Full reserve, no leaning. Never represent a game-space speed as km/h.
	var speed:=float(stats.speed)*Condition.load_speed_factor(stats)
	var drain:=Condition.drain_rate(stats)
	if mount:return [float(stats.stability),Condition.endurance(stats),speed,drain]
	return [roundi(float(stats.helmet)*100),roundi(float(stats.armor)*100),speed,drain]

# First-clear shortcut. Prefer completing a partial set, then the warmest
# affordable set. Never replace an owned item or charge on a recommendation.
static func starter_option(items: Array, profile: Dictionary) -> String:
	var best := ""
	var best_count := 3
	for key in ["padded", "leather", "light"]:
		var offer := quote(items, profile, key)
		if offer.is_empty() or offer.same or offer.price > profile.coins:
			continue
		var count: int = offer.missing.size()
		if count < best_count:
			best_count = count
			best = key
	return best
