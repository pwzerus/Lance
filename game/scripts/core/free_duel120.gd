extends RefCounted
## Free matches choose a visible opponent kit and a delayed AI profile.
## Campaign profiles and shared damage, motion and break rules are unchanged.
const Catalogue=preload("res://scripts/core/catalogue.gd")
const NAMES=["入门","简单","中等","高级"]
const NOTES=["前两轮防守，末轮攻胸","首轮防守，次轮攻头，末轮攻胸","每轮出枪，后两轮可能变线","反应迅速，主动变线试探"]
const PROFILES=[
	{"skill":0.0,"awareness":0.0,"training":.85,"pressure_ease":1.0,"aggression":.25,"feint":false,"attack_lesson":"fixed","lesson_lines":["body","body","body"],"attack_passes":[3]},
	{"skill":.30,"awareness":.30,"training":.45,"pressure_ease":.88,"aggression":.45,"feint":false,"attack_lesson":"fixed","lesson_lines":["body","head","body"],"attack_passes":[2,3]},
	{"skill":1.0,"awareness":1.0,"training":0.0,"pressure_ease":.25,"aggression":.65,"feint":false,"attack_lesson":"change_once","lesson_lines":["body","head","flank"],"lesson_change_passes":[2,3]},
	{"skill":2.0,"awareness":2.0,"training":0.0,"pressure_ease":0.0,"aggression":.75,"feint":true,"head_evade":false,"braced_lean":.42}
]
static func difficulty(profile:Dictionary)->int:
	return clampi(int(profile.get("settings",{}).get("free_difficulty",0)),0,3)
static func ai_profile(profile:Dictionary)->Dictionary:
	return PROFILES[difficulty(profile)].duplicate(true)
static func equipped_era(items:Array,profile:Dictionary)->int:
	var eras=[]
	for slot in ["armor","helmet","lance","shield"]:
		var item=Catalogue.find(items,str(profile.get("equipped",{}).get(slot,"")))
		eras.append(clampi(int(item.get("era",0)),0,4))
	eras.sort()
	# One expensive lance must not silently upgrade every enemy armour slot.
	return int(eras[1])
static func opponent_era(items:Array,profile:Dictionary)->int:
	var tier=difficulty(profile)
	if tier==0:return 0
	var unlocked=Catalogue.era_for_renown(int(profile.get("renown",0)))
	return mini(unlocked,equipped_era(items,profile)+(1 if tier==3 else 0))
static func opponent_stats(items:Array,profile:Dictionary,practice:bool=false)->Dictionary:
	if not practice and difficulty(profile)==0:
		# A real starter light lance has shorter reach and lower power; these
		# are its catalogue stats, not hidden damage/health difficulty bonuses.
		return Catalogue.stats(items,{"armor":"mail_basic","helmet":"helm_nasal","lance":"eng_lance_light_0","horse":"horse_bay","crest":"crest_chevron","shield":"shield_basic","caparison":"caparison_none"})
	return Catalogue.opponent_stats(items,0 if practice else opponent_era(items,profile))
static func description(items:Array,profile:Dictionary)->String:
	var tier=difficulty(profile)
	return "对手装备  "+Catalogue.ERAS[opponent_era(items,profile)]+"    ·    "+("基础轻枪" if tier==0 else ("不超过已解锁年代" if tier==3 else "随当前装备调整"))
