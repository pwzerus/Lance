extends RefCounted
## RIVAL-160. Riders already beaten in the campaign return as named rivals.
## A rival remembers only what he could see last time: the player's lance line
## and shield line as each pass closed. Memory moves his opening guard and his
## choice of target. It never touches damage, health, contact or break rules.
const Campaign = preload("res://scripts/core/campaign.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Spoils = preload("res://scripts/core/spoils161.gd")
const MAX_STAGE = 2
# WAGER-161. A stake must match this share of the keepsake's worth. A lost
# piece waits with the rival and costs this share of its price to ransom.
const STAKE_SHARE = .40
const RANSOM_SHARE = .50
const PURSE_FLOOR = 100
const STAKE_SLOTS = ["armor","helmet","shield","lance","horse"]
const STAGE_NAMES = ["初识","较劲","死敌"]
const ZONES = ["head","body","flank"]
const ZONE_NAMES = ["头","胸","腹"]
# Keyed by the campaign level that introduces the rider. "lines" is his own
# attacking habit over three passes; riders without it choose for themselves.
# RIVAL-165: one at level 5, then every chapter's champion. The former ten
# crowded levels 4, 8, 10 and 18, 20, then left twenty levels before the last.
# LEVEL-167 keeps that rhythm to level 200.
const RIVALS = {
	5:{"title":"抢跑的轻骑","habit":"冲得早，先胸后头。","lines":["body","head","body"]},
	10:{"title":"乡间冠军","habit":"三轮换三条线，从胸口开始。","lines":["body","head","flank"]},
	20:{"title":"郡守的铁塔","habit":"重甲稳马，前两轮硬撞胸口。","lines":["body","body","head"]},
	30:{"title":"换线的骗子","habit":"第二轮起，先亮一枪再变线。","lines":["body","flank","head"],"change":[2,3]},
	40:{"title":"不动的石门","habit":"大盾守得稳，三轮由低到高。","lines":["flank","body","head"]},
	50:{"title":"金枪得主","habit":"没有固定枪线，看准空当才出手。","lines":[]},
	60:{"title":"王家重骑","habit":"没有固定枪线，重枪压人。","lines":[]},
	70:{"title":"夺盔的猎手","habit":"追着头盔打，末轮可能变线。","lines":["head","head","body"],"change":[3]},
	80:{"title":"桂冠守护者","habit":"没有固定枪线，会用假动作试探。","lines":[]},
	90:{"title":"守城的队长","habit":"爱打下路，中间换一次胸口。","lines":["flank","body","flank"]},
	100:{"title":"平原飞骑","habit":"一开场就全速，先头后胸。","lines":["head","body","head"]},
	110:{"title":"砸门的重枪","habit":"每轮都瞄胸口，靠力气取胜。","lines":["body","body","body"]},
	120:{"title":"赶长路的老手","habit":"没有固定枪线，等你先露空当。","lines":[]},
	130:{"title":"摘盔的刺客","habit":"只有一枪，直奔头盔。","lines":["head"]},
	140:{"title":"磨人的老龟","habit":"五轮由低打到高。","lines":["flank","flank","body","head","head"]},
	150:{"title":"变戏法的人","habit":"每轮都先亮一枪，再变线。","lines":["head","flank","body"],"change":[1,2,3]},
	160:{"title":"抢先的长枪","habit":"没有固定枪线，靠枪长先碰到你。","lines":[]},
	170:{"title":"黑羽猎手","habit":"先头后胸再打头，第二轮起会变线。","lines":["head","body","head"],"change":[2,3]},
	180:{"title":"一锤定音","habit":"只有一枪，直撞胸口。","lines":["body"]},
	190:{"title":"渡鸦骑士","habit":"没有固定枪线，假动作很多。","lines":[]},
	200:{"title":"桂冠之主","habit":"没有固定枪线，五轮都在找你的破绽。","lines":[]}
}

static func numbers() -> Array:
	return RIVALS.keys()

static func unlocked(profile: Dictionary, number: int) -> bool:
	return RIVALS.has(number) and number in profile.get("campaign_cleared",[])

static func blank() -> Dictionary:
	return {"wins":0,"losses":0,"draws":0,"last":0,"aims":[],"guards":[],"held":""}

static func record(profile: Dictionary, number: int) -> Dictionary:
	var saved: Variant = profile.get("rivals160",{}).get(str(number))
	return saved if saved is Dictionary else blank()

static func stage(entry: Dictionary) -> int:
	return clampi(int(entry.wins),0,MAX_STAGE)

static func settled(entry: Dictionary) -> bool:
	return int(entry.wins)>MAX_STAGE

static func waiting(profile: Dictionary) -> int:
	return numbers().filter(func(n):return unlocked(profile,n) and not settled(record(profile,n))).size()

static func _whole(value: Variant, low: int, high: int) -> int:
	if (value is int or value is float) and is_finite(float(value)):
		return int(clampf(float(value),low,high))
	return 0

static func sanitize(raw: Variant, items: Array = [], owned: Array = []) -> Dictionary:
	var clean = {}
	var held = []
	if not raw is Dictionary: return clean
	for number in numbers():
		var source: Variant = raw.get(str(number))
		if not source is Dictionary: continue
		var entry = blank()
		for key in ["wins","losses","draws"]: entry[key] = _whole(source.get(key),0,999999)
		entry.last = _whole(source.get("last"),-1,1)
		for key in ["aims","guards"]:
			if not source.get(key) is Array: continue
			for line in source[key]:
				if (line is int or line is float) and is_finite(float(line)) and int(line)>=0 and int(line)<=2 and entry[key].size()<3: entry[key].append(int(line))
		# Never let a damaged save hold a starter, a keepsake or an owned piece.
		var piece = Catalogue.find(items,str(source.get("held","")))
		if not piece.is_empty() and _stakeable(piece) and piece.id not in owned and piece.id not in held:
			entry.held = str(piece.id)
			held.append(piece.id)
		clean[str(number)] = entry
	# RIVAL-165: a rider who left the register hands back whatever he held.
	for key in raw:
		if clean.has(str(key)) or not raw[key] is Dictionary: continue
		var piece = Catalogue.find(items,str(raw[key].get("held","")))
		if not piece.is_empty() and _stakeable(piece) and piece.id not in owned and piece.id not in held: owned.append(str(piece.id))
	return clean

## The line used in more than half of the remembered passes, or -1.
static func habit(lines: Array) -> int:
	for line in range(3):
		if lines.count(line)*2>lines.size(): return line
	return -1

## passes: {pass number: {"aim":0..2, "guard":-1..2}} as observed by the AI.
static func remember(profile: Dictionary, number: int, outcome: int, passes: Dictionary) -> Dictionary:
	var entry = record(profile,number).duplicate(true)
	var key = "wins" if outcome>0 else ("losses" if outcome<0 else "draws")
	entry[key] += 1
	entry.last = signi(outcome)
	# A bout abandoned before any approach leaves the older memory in place.
	if not passes.is_empty():
		entry.aims = []
		entry.guards = []
		var order = passes.keys()
		order.sort()
		for id in order:
			if int(passes[id].aim)>=0: entry.aims.append(int(passes[id].aim))
			if int(passes[id].guard)>=0: entry.guards.append(int(passes[id].guard))
	profile.rivals160[str(number)] = entry
	return entry

static func trophy(items: Array, number: int) -> Dictionary:
	return Catalogue.find(items,str(Spoils.TROPHIES[number].id))

static func has_trophy(profile: Dictionary, number: int) -> bool:
	return Spoils.TROPHIES[number].id in profile.get("owned",[])

static func _stakeable(item: Dictionary) -> bool:
	return str(item.slot) in STAKE_SLOTS and int(item.price)>0 and not item.get("award_only",false)

static func stake_value(items: Array, number: int) -> int:
	return roundi(float(trophy(items,number).price)*STAKE_SHARE/10.0)*10

## What replacing the piece would cost. A second finish is worth its paint.
static func worth(owned: Array, item: Dictionary) -> int:
	return Catalogue.purchase_price(owned.filter(func(id):return id!=item.id),item)

static func ransom(owned: Array, item: Dictionary) -> int:
	return maxi(1,roundi(worth(owned,item)*RANSOM_SHARE))

## Which rival keeps this piece, or 0.
static func holder(profile: Dictionary, item_id: String) -> int:
	for number in numbers():
		if record(profile,number).held==item_id: return number
	return 0

## choice is "coins" or an equipment slot. An empty result means not allowed.
static func wager(items: Array, profile: Dictionary, number: int, choice: String) -> Dictionary:
	if choice.is_empty() or not unlocked(profile,number) or has_trophy(profile,number) or record(profile,number).held!="": return {}
	var need = stake_value(items,number)
	if choice=="coins":
		return {"kind":"coins","amount":need} if int(profile.coins)-need>=PURSE_FLOOR else {}
	if choice not in STAKE_SLOTS: return {}
	var item = Catalogue.find(items,str(profile.equipped.get(choice,"")))
	if item.is_empty() or not _stakeable(item) or worth(profile.owned,item)<need: return {}
	return {"kind":"gear","item":str(item.id)}

static func wager_name(items: Array, bet: Dictionary) -> String:
	return "%d 银币" % bet.amount if bet.kind=="coins" else "「%s」" % short_name(Catalogue.find(items,bet.item))

static func short_name(item: Dictionary) -> String:
	return str(item.get("name","")).split(" · ")[-1]

## Take a piece out of the armoury. The best remaining piece is put on.
static func surrender(items: Array, profile: Dictionary, item_id: String) -> void:
	var item = Catalogue.find(items,item_id)
	profile.owned.erase(item_id)
	if profile.equipped.get(item.slot,"")!=item_id: return
	var best = {}
	for id in profile.owned:
		var other = Catalogue.find(items,str(id))
		if other.get("slot","")==item.slot and (best.is_empty() or int(other.price)>int(best.price)): best = other
	profile.equipped[item.slot] = str(best.id)

## Observed facts only. His exact next target is never disclosed.
static func memory_text(entry: Dictionary, just_ended: bool = false) -> String:
	var met = int(entry.wins)+int(entry.losses)+int(entry.draws)
	if met==0: return "他还没摸清你的路数。"
	var aim = habit(entry.aims)
	var guard = habit(entry.guards)
	var when = "这场" if just_ended else "上次"
	if aim<0 and guard<0: return "你%s变化多，他没看出习惯。" % when
	var parts = PackedStringArray()
	if aim>=0: parts.append("%d 轮攻%s" % [entry.aims.count(aim),ZONE_NAMES[aim]])
	if guard>=0: parts.append("%d 轮护%s" % [entry.guards.count(guard),ZONE_NAMES[guard]])
	return "他%s：你%s有 %s。" % ["记住了" if just_ended else "记得",when,"，".join(parts)]

static func advice(entry: Dictionary) -> String:
	var aim = habit(entry.aims)
	var guard = habit(entry.guards)
	if aim>=0 and guard>=0: return "首轮他会先护%s，也会绕开你常守的部位。换枪线，也换盾位。" % ZONE_NAMES[aim]
	if aim>=0: return "首轮他会先护%s。换一条枪线。" % ZONE_NAMES[aim]
	if guard>=0: return "他会绕开你常守的部位。看清枪尖再定盾位。"
	return ""

static func callout(entry: Dictionary) -> String:
	var aim = habit(entry.aims)
	if aim>=0: return "他记得你爱攻%s，已提前护住" % ZONE_NAMES[aim]
	return "他记得你爱护%s，会另找空当" % ZONE_NAMES[habit(entry.guards)] if habit(entry.guards)>=0 else ""

static func coins(number: int, entry: Dictionary) -> int:
	var boss = number%Campaign.PER_CHAPTER==0
	if settled(entry): return Campaign.replay_coins(number,boss)
	return roundi(Campaign.reward_coins(number,boss)*[.25,.4,.6][stage(entry)])

static func renown(entry: Dictionary) -> int:
	return 1 if int(entry.wins)==MAX_STAGE else 0

static func lines_for(number: int, guard: int) -> Array:
	var lines: Array = RIVALS[number].lines.duplicate()
	if guard<0: return lines
	# He stops striking where the shield usually was. The other passes keep
	# his own habit, so a player who changes guard can still read him.
	var open_line = "head" if guard!=0 else "body"
	for i in range(lines.size()):
		if lines[i]==ZONES[guard]: lines[i] = open_line
	return lines

static func _upgrade(items: Array, id: String, steps: int) -> String:
	var cut = id.rfind("_")
	if steps<=0 or cut<0 or not id.substr(cut+1).is_valid_int(): return id
	var better = id.left(cut+1)+str(mini(5,int(id.substr(cut+1))+steps))
	return id if Catalogue.find(items,better).is_empty() else better

## A complete match description, rebuilt before every bout from the save.
static func encounter(items: Array, profile: Dictionary, number: int, staked: bool = false) -> Dictionary:
	if not RIVALS.has(number): return {}
	var entry = record(profile,number)
	var step = stage(entry)
	var level = Campaign.level(items,number).duplicate(true)
	level.opponent = str(level.opponent).trim_prefix("冠军 ")
	level.mode = "arena"
	level.archetype_name = str(RIVALS[number].title)
	# Visible gear improves with the feud. Shields keep their weight class.
	for slot in ["armor","helmet","lance"]:
		level.equipment[slot] = _upgrade(items,str(level.equipment[slot]),step)
	# He rides with what he puts up, so the player sees and meets the prize.
	if staked:
		var prize = trophy(items,number)
		level.equipment[prize.slot] = prize.id
		level.archetype_name += " · 赌「%s」" % prize.name
	var ai: Dictionary = level.ai
	ai.skill = minf(2.0,float(ai.skill)+.12*step)
	ai.awareness = minf(2.0,float(ai.awareness)+.12*step)
	ai.training = maxf(0.0,float(ai.get("training",0.0))-.20*(step+1))
	for key in ["attack_lesson","lesson_lines","lesson_offset","lesson_change_passes"]: ai.erase(key)
	var guard = habit(entry.guards)
	var lines = lines_for(number,guard)
	if not lines.is_empty():
		ai.lesson_lines = lines
		ai.lesson_offset = 0
		ai.attack_lesson = "change_once" if RIVALS[number].has("change") else "show_line"
		if RIVALS[number].has("change"): ai.lesson_change_passes = RIVALS[number].change.duplicate()
		ai.feint = false
	if float(ai.awareness)<.5 and not ai.has("guard_lesson135"): ai.guard_lesson135 = 1
	ai.remember160 = {"aim":habit(entry.aims),"guard":guard}
	level.rival160 = {"stage":step,"callout":callout(entry)}
	return level
