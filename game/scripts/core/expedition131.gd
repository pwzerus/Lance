extends RefCounted
## One saved decision at a time. Offers are derived from a seed and win count
## so reopening the game cannot reroll a shop, an opponent or an upgrade.
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Knacks = preload("res://scripts/core/knacks164.gd")
const MODES = {"quest":"骑士远征","daily":"每日挑战","endless":"无尽锦标赛"}
const RANKS = ["普通","稀有","传奇"]
const REWARDS = [0,30,55,80,100,140,180,200,250,300,350,390,430,470,500,700]
const KITS = {
	"light":["游骑士","轻杆骑枪 · 调枪灵活","horse_bay","eng_shield_0"],
	"long":["巡境骑士","长杆骑枪 · 远距先手","horse_bay","fr_shield_0"],
	"stout":["守门骑士","重杆骑枪 · 冲击强劲","horse_cob","de_shield_0"]
}
const START = {"armor":"mail_basic","helmet":"helm_nasal","crest":"crest_bend","caparison":"caparison_none"}
# Multipliers on known combat stats, flat points for protection, or a
# one-time payment. Persistent benefits apply only inside this expedition.
const CARDS = {
	"reins":["老练骑手","稳定 +5%",{"stability":.05}],
	"wind":["调息","耐力 +8%",{"endurance":.08}],
	"spurs":["银马刺","速度 +3%",{"speed":.03}],
	"oak":["橡木衬板","盾耐久 +15%",{"shield_capacity":.15}],
	"ash":["精选白蜡木","枪耐久 +15%",{"durability":.15}],
	"silver":["领主赏金","立即获得 110 远征银币",{"cash":110}],
	"bargain":["商会信物","商人收费降低 15%",{"discount":.15}],
	"stride":["长步","速度 +5% · 稳定 −3%",{"speed":.05,"stability":-.03}],
	"reserve":["保存体力","耐力 +12% · 速度 −2%",{"endurance":.12,"speed":-.02}],
	"balance":["深鞍","稳定 +9% · 速度 −3%",{"stability":.09,"speed":-.03}],
	"grip":["握持训练","冲击 +8% · 调枪 −4%",{"power":.08,"lance_handling":-.04}],
	"pivot":["轻握","调枪 +14% · 冲击 −3%",{"lance_handling":.14,"power":-.03}],
	"cover":["包铁盾缘","盾耐久 +25% · 移盾 −5%",{"shield_capacity":.25,"shield_handling":-.05}],
	"nimble":["轻盾带","移盾 +15% · 盾耐久 −8%",{"shield_handling":.15,"shield_capacity":-.08}],
	"lining":["双层衬垫","胸甲防护 +5 · 速度 −2%",{"armor":.05,"speed":-.02}],
	"brow":["眉甲","头盔防护 +5 · 调枪 −3%",{"helmet":.05,"lance_handling":-.03}],
	"escort":["护送赏金","立即获得 60 远征银币 · 稳定 +3%",{"cash":60,"stability":.03}],
	"sprint":["疾行","速度 +4% · 耐力 −3%",{"speed":.04,"endurance":-.03}],
	"rivet":["铆接","枪耐久与盾耐久各 +10%",{"durability":.10,"shield_capacity":.10}],
	"stable":["马房津贴","立即获得 70 远征银币 · 耐力 +4%",{"cash":70,"endurance":.04}],
	"fury":["碎盾之怒","盾碎之后，下一次命中的冲击 +45%",{}],
	"shatter":["舍盾保身","打碎你盾牌的那一击不伤体力，落马冲击只剩三成半",{}],
	"riposte":["以守为攻","用盾接下来枪后，下一次命中的冲击 +22%",{}],
	"mend":["修盾匠","盾未碎时，每轮之间修回三成耐久",{}],
	"anchor":["稳如磐石","前倾支撑时，受到的落马冲击 −18%",{}],
	"opener":["先声夺人","首轮命中的冲击 +28%，其余两轮 −6%",{}],
	"breath":["越战越勇","每次命中，坐骑立刻恢复 30 马力",{}],
	"feint":["变招","打中的部位与上次不同，冲击 +22%。盾不算",{}],
	"focus":["专攻一处","接连打中同一部位，冲击 +24%。盾也算",{}],
	"splinter":["断枪夺彩","有效命中并折断骑枪时，多得 1 分",{}],
	"charger":["名驹","速度 +7% · 耐力 +5%",{"speed":.07,"endurance":.05}],
	"smith":["王室铁匠","头盔与胸甲防护各 +6",{"helmet":.06,"armor":.06}],
	"master":["武艺精进","调枪 +15% · 冲击 +5%",{"lance_handling":.15,"power":.05}],
	"purse":["丰厚酬金","立即获得 240 远征银币",{"cash":240}],
	"wedge":["锋芒","冲击 +12%",{"power":.12}],
	"vault":["金库钥匙","立即获得 100 远征银币 · 商人减价 20%",{"cash":100,"discount":.20}],
	"freehand":["弃盾轻身","盾碎之后，调枪 +30%，速度 +8%",{}],
	"grudge":["血勇","体力每失去 20，命中的冲击 +7%",{}],
	"squire":["换盾侍从","每场一次，盾碎后下一轮递上七成新的盾",{}],
	"closer":["决胜一枪","第三轮命中的冲击 +35%",{}],
	"fresh":["满力冲锋","晚些催马：命中时马力不低于六成，冲击 +18%",{}],
	"helm":["夺盔","打中头部多得 1 分，打在盾上不得分",{}],
	"last":["孤注一掷","只剩一条命时冲击 +25%、稳定 +12%",{"power":.25,"stability":.12}],
	"windlord":["风之骑士","速度 +9% · 调枪 +16%",{"speed":.09,"lance_handling":.16}],
	"tower":["移动堡垒","胸甲防护 +10 · 盾耐久 +40%",{"armor":.10,"shield_capacity":.40}],
	"duke":["公爵赞助","立即获得 300 远征银币 · 冲击 +8%",{"cash":300,"power":.08}],
	"oath":["不落之誓","每场一次，本会把你打落马的冲击减到一半以下",{}],
	"adept":["融会贯通","规则增益带来的冲击加成提高一半",{}]
}
# ROUTE-164 replaced these plain bonuses. A quest already under way keeps
# the ones it holds; they are never offered again.
const RETIRED = {
	"wrist":["灵腕","调枪 +8%",{"lance_handling":.08}],
	"guard":["举盾训练","移盾 +8%",{"shield_handling":.08}],
	"force":["贯势","冲击 +5%",{"power":.05}],
	"padding":["加厚衬衣","胸甲防护 +3",{"armor":.03}],
	"coif":["锁甲头巾","头盔防护 +3",{"helmet":.03}],
	"rest":["牧场休整","耐力 +5% · 稳定 +2%",{"endurance":.05,"stability":.02}],
	"drill":["晨练","移盾与调枪各 +5%",{"shield_handling":.05,"lance_handling":.05}],
	"escort_guard":["扈从","盾耐久 +10% · 胸甲防护 +2",{"shield_capacity":.10,"armor":.02}],
	"rings":["密环","头盔与胸甲防护各 +2",{"helmet":.02,"armor":.02}],
	"practice":["比武教习","调枪 +5% · 冲击 +3%",{"lance_handling":.05,"power":.03}],
	"saddle":["骑士鞍","稳定 +11%",{"stability":.11}],
	"guardian":["卫队长","移盾 +12% · 盾耐久 +20%",{"shield_handling":.12,"shield_capacity":.20}],
	"oakheart":["橡木之心","盾耐久 +38%",{"shield_capacity":.38}],
	"watch":["守夜人","稳定 +6% · 移盾 +12%",{"stability":.06,"shield_handling":.12}],
	"steward":["总管","耐力 +15% · 稳定 +5%",{"endurance":.15,"stability":.05}],
	"banner":["掌旗官","枪耐久 +30% · 冲击 +7%",{"durability":.30,"power":.07}],
	"crown":["不屈桂冠","稳定 +12% · 头盔防护 +8",{"stability":.12,"helmet":.08}],
	"twins":["双星","移盾与调枪各 +22%",{"shield_handling":.22,"lance_handling":.22}]
}

static func rank_of(key: String) -> int:
	var index = CARDS.keys().find(key)
	return 2 if index>=42 else (1 if index>=30 else 0)

static func card(key: String) -> Array:
	return CARDS[key] if CARDS.has(key) else RETIRED[key]

static func _titles(keys: Array) -> String:
	return "、".join(keys.map(func(key):return card(key)[0]))

## One line for the battle notice. Empty when no card did anything.
static func knack_text(event: Dictionary, side: int) -> String:
	if event.get("type","")=="knack":
		if int(event.fighter)!=side: return ""
		return _titles([event.key])+("：新盾已递上" if event.key=="squire" else "：盾牌已修补")
	if int(event.get("defender",-1))==side and event.has("saved164"):
		return _titles([event.saved164])+("：你稳在马上" if event.saved164=="oath" else "：盾替你挡下了这一击")
	if int(event.get("attacker",-1))!=side or not event.has("knacks164"): return ""
	var share = roundi(float(event.get("knack_share164",0.0))*100)
	var extra = event.knacks164.filter(func(key):return key in ["helm","splinter"]).size()
	if share>0: return "%s：冲击 +%d%%" % [_titles(event.knacks164),share]
	return "%s：多得 %d 分" % [_titles(event.knacks164),extra] if extra>0 else ""

static func armed_text(fighter: Dictionary, pass_number: int) -> String:
	var keys = Knacks.armed(fighter,pass_number)
	return "" if keys.is_empty() else "就绪："+_titles(keys.slice(0,3))

## Two of the four schools, fixed by the quest's seed. A seed never reveals
## the other two, so one favourite set of cards cannot carry every quest. All
## four open past the fifteenth win, where an endless season needs them.
static func schools(run: Dictionary) -> Array:
	if int(run.wins)>15: return Knacks.DRAWN.duplicate()
	var pairs = []
	for i in range(4):
		for j in range(i+1,4): pairs.append([Knacks.DRAWN[i],Knacks.DRAWN[j]])
	return pairs[posmod(hash("schools164:%d" % int(run.seed)),pairs.size())]

static func school_names(run: Dictionary) -> String:
	return "、".join(schools(run).map(func(key):return Knacks.SCHOOLS[key]))

static func start(mode: String, kit: String, seed_value: int, day: String) -> Dictionary:
	if not MODES.has(mode) or not KITS.has(kit): return {}
	var gear = START.duplicate()
	gear.merge({"lance":"eng_lance_"+kit+"_0","horse":KITS[kit][2],"shield":KITS[kit][3]})
	return {"mode":mode,"seed":seed_value,"day":day,"kit":kit,"gear":gear,"wins":0,"lives":3,"losses":0,
		"silver":150,"cards":[],"stage":"ready","elite":false,"turn":0,"reroll":0,"payout":0}

static func restore(raw: Variant, items: Array) -> Dictionary:
	if not raw is Dictionary or not MODES.has(raw.get("mode")) or not KITS.has(raw.get("kit")): return {}
	if raw.get("stage") not in ["ready","pick","road","ended"] or not raw.get("day") is String: return {}
	if not raw.get("cards") is Array or not raw.get("gear") is Dictionary or not raw.get("elite") is bool: return {}
	var run = start(raw.mode,raw.kit,1,raw.day)
	for key in ["seed","wins","lives","losses","silver","turn","reroll","payout"]:
		var value = raw.get(key)
		if not (value is int or value is float) or not is_finite(value) or value<0 or value>2147483647 or int(value)!=value: return {}
		run[key] = int(value)
	if run.lives>3 or run.reroll>1 or (run.lives==0 and raw.stage!="ended"): return {}
	if run.lives+run.losses<3 or (raw.stage!="ended" and run.payout>0): return {}
	if raw.stage=="pick" and (run.wins==0 or run.wins!=raw.cards.size()+1): return {}
	if raw.stage=="road" and run.wins==0: return {}
	if raw.stage in ["ready","road"] and raw.cards.size()!=mini(run.wins,CARDS.size()): return {}
	if raw.stage=="pick" and raw.cards.size()>=CARDS.size(): return {}
	if raw.stage=="ended" and run.lives>0 and (raw.mode=="endless" or run.wins!=15): return {}
	if run.wins<raw.cards.size() or run.wins>1000000: return {}
	if raw.mode!="endless" and (run.wins>15 or (run.wins==15 and raw.stage!="ended")): return {}
	for slot in run.gear:
		var id = str(raw.gear.get(slot,""))
		if Catalogue.find(items,id).get("slot","")!=slot: return {}
		run.gear[slot] = id
	for key in raw.cards:
		if not (CARDS.has(key) or RETIRED.has(key)) or key in run.cards: return {}
		run.cards.append(key)
	run.stage = raw.stage
	run.elite = raw.elite
	return run

static func rng_for(run: Dictionary, offset: int) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = int(run.seed)+int(run.wins)*7919+offset
	return rng

static func _dominates(a: Dictionary, b: Dictionary) -> bool:
	for field in a:
		if a[field]<b.get(field,0): return false
	for field in b:
		if a.get(field,0)<b[field]: return false
	return true

static func _distinct_choice(key: String, picks: Array) -> bool:
	# Last stand has a life requirement, so its nominal bonus is conditional.
	if key=="last" or Knacks.CARDS.has(key): return true
	var candidate = CARDS[key][2]
	for other in picks:
		if other=="last" or Knacks.CARDS.has(other): continue
		var previous = CARDS[other][2]
		if _dominates(previous,candidate) or _dominates(candidate,previous): return false
	return true

static func offers(run: Dictionary) -> Array:
	var rng = rng_for(run,53+int(run.reroll))
	var open = schools(run)+["any"]
	var pool = CARDS.keys().filter(func(key):return key not in run.cards and (not Knacks.CARDS.has(key) or Knacks.CARDS[key] in open))
	# A school already begun turns up more often, so a style can grow.
	var begun = run.cards.map(func(key):return Knacks.CARDS.get(key,""))
	if run.reroll==1 and pool.size()>=6:
		var original = run.duplicate()
		original.reroll = 0
		for old in offers(original): pool.erase(old)
	var picks = []
	for i in range(3):
		if pool.is_empty(): break
		var roll = rng.randf()
		var rank = 2 if roll<.055 else (1 if roll<.32 else 0)
		if i==0 and int(run.wins)%5==0: rank = 2
		elif i==0 and run.elite: rank = maxi(1,rank)
		var distinct = pool.filter(func(key):return _distinct_choice(key,picks))
		if distinct.is_empty(): distinct = pool
		# The middle card always changes a rule while any is left.
		var ruled = distinct.filter(func(key):return Knacks.CARDS.has(key)) if i==1 else []
		if not ruled.is_empty(): distinct = ruled
		var choices = distinct.filter(func(key):return rank_of(key)==rank)
		# Late in an endless run one rarity can be exhausted before the
		# others. Preserve an elite's promised rare-or-better first pick.
		if choices.is_empty() and i==0 and (run.elite or int(run.wins)%5==0):
			choices = distinct.filter(func(key):return rank_of(key)>=1)
		if choices.is_empty(): choices = distinct
		choices = choices+choices.filter(func(key):return Knacks.CARDS.get(key,"any")!="any" and Knacks.CARDS[key] in begun)
		var key = choices[rng.randi_range(0,choices.size()-1)]
		pool.erase(key)
		picks.append(key)
	return picks

static func stats(items: Array, run: Dictionary) -> Dictionary:
	var result = Catalogue.stats(items,run.gear)
	var effects = {}
	for key in run.cards:
		if key=="last" and run.lives!=1: continue
		var mods = card(key)[2]
		for field in mods:
			if field not in ["cash","discount"]:
				effects[field] = float(effects.get(field,0))+float(mods[field])
	for field in effects:
		if field in ["armor","helmet"]:
			result[field] = minf(.60,float(result[field])+effects[field])
		else:
			result[field] = float(result.get(field,1.0))*(1.0+effects[field])
	var caps = {"speed":1.35,"stability":1.50,"endurance":1.30,"power":1.65}
	for field in caps:
		result[field] = minf(result[field],caps[field])
	var rules = run.cards.filter(func(key):return Knacks.CARDS.has(key))
	if not rules.is_empty(): result["knacks164"] = rules
	return result

# The final campaign level is a champion. Capping all late opponents at 80
# made an entire endless season identical, with only the prefix changing.
static func _late_rival(run: Dictionary, n: int) -> int:
	var offset := int(run.seed)%18
	if n%5==0:
		return [70,80,60][(offset+int(n/5.0))%3]
	# Walk the two veteran brackets in a seeded, coprime stride. A wager
	# raises the bracket, keeping the rival's place in the rotation.
	var position := (offset+5*(n-31))%18
	return (71 if run.elite or position>=9 else 61)+position%9

static func encounter(items: Array, run: Dictionary) -> Dictionary:
	var n = int(run.wins)+1
	var boss = n%5==0
	var base = [1,3,6,8,10,12,15,18,23,30,32,36,41,45,50]
	var number = base[n-1] if n<=15 else mini(80,50+(n-15)*2)
	if n>30:
		number = _late_rival(run,n)
	elif not boss:
		number = clampi(number+rng_for(run,7).randi_range(0,2)+(5 if run.elite else 0),1,79)
		if number%10==0: number -= 1
	var level = Campaign.level(items,number).duplicate(true)
	level["expedition"] = true
	level["player_stats"] = stats(items,run)
	level["journey_seed"] = rng_for(run,1107+int(run.turn)).randi_range(1,2147483646)
	level["lives"] = run.lives
	level.number = n
	level.mode = "arena"
	level.boss = boss
	var opponent_name = str(level.opponent).trim_prefix("冠军 ").trim_prefix("冠军")
	level.opponent = ("冠军 · " if boss else ("精英 · " if run.elite else ""))+opponent_name
	return level

static func purse_for(victory: int, elite: bool) -> int:
	return (120 if victory%5==0 else 75)*(2 if elite else 1)

static func road(run: Dictionary) -> Array:
	var step = int(run.wins)
	var rng = rng_for(run,103)
	var options = [{"id":"ride","name":"直赴赛场","text":"领取 45 远征银币","cost":0}]
	var tier = mini(5,1+int(step/3.0))
	var slots = ["armor","helmet","lance","shield"]
	# Exclude offers that merely change the region of an existing item.
	var available = slots.filter(func(slot):return not str(run.gear[slot]).ends_with("_"+str(tier)))
	var offer_slot = available[rng.randi_range(0,available.size()-1)] if not available.is_empty() else ""
	var region = Campaign.REGION_KEYS[rng.randi_range(0,3)]
	var type = "lance_"+run.kit if offer_slot=="lance" else offer_slot
	var gear_id = "%s_%s_%d" % [region,type,tier]
	var discount = (15 if "bargain" in run.cards else 0)+(20 if "vault" in run.cards else 0)
	# Multiply by the integer percentage first. Subtracting 35 * .01
	# from 1 put 130 * 65% just below the half-coin rounding boundary.
	var cost = roundi((110+20*tier)*(100-discount)/100.0)
	if offer_slot.is_empty():
		options.append({"id":"gift","name":"商会分红","text":"每件行装均达本档，领取 90 远征银币。","cost":0})
	else:
		options.append({"id":"trade","name":"流动商人","text":"本次远征换装","cost":cost,"slot":offer_slot,"item":gear_id})
	var event = rng.randi_range(0,2)
	if run.lives<3 and (event==0 or run.lives==1):
		options.append({"id":"heal","name":"修道院","text":"恢复一条命，至多三条","cost":140})
	elif event==1 or (step+1)%5==0:
		var horse = ["horse_grey","horse_chestnut","horse_e1","horse_e2","horse_courser","horse_steady"][tier]
		if horse==run.gear.horse: horse="horse_courser" if horse!="horse_courser" else "horse_steady"
		options.append({"id":"remount","name":"皇家马厩","text":"本次远征更换坐骑","slot":"horse","item":horse,"cost":cost})
	else:
		var elite_text = "落败扣一命，重赛仍须迎战精英。\n获胜得 %d 远征银币" % purse_for(step+1,true)
		if CARDS.keys().any(func(key):return rank_of(key)>=1 and key not in run.cards):
			elite_text += "\n首组必有稀有或传奇增益"
		options.append({"id":"elite","name":"精英挑战 · 贵族的赌约","text":elite_text,"cost":0})
	return options

static func decide(run: Dictionary, action: String) -> bool:
	if run.stage=="pick":
		if action=="reroll" and run.reroll==0 and run.silver>=60 and run.cards.size()<=CARDS.size()-6:
			run.silver -= 60
			run.reroll = 1
		elif action in offers(run):
			run.cards.append(action)
			run.silver += int(CARDS[action][2].get("cash",0))
			run.stage = "road"
			run.elite = false
		else: return false
	elif run.stage=="road":
		var valid = false
		for option in road(run):
			if action!=option.id or run.silver<option.cost: continue
			if option.has("item"):
				if run.gear[option.slot]==option.item: return false
				run.gear[option.slot] = option.item
			run.silver -= option.cost
			if action=="ride": run.silver += 45
			if action=="gift": run.silver += 90
			if action=="elite": run.elite = true
			if action=="heal": run.lives = mini(3,run.lives+1)
			valid = true
			break
		if not valid: return false
		run.stage = "ready"
	else: return false
	run.turn += 1
	return true

static func payout_for(run: Dictionary, records: Dictionary, wins: int) -> int:
	if run.mode=="daily" and run.day==records.get("paid_day",""): return 0
	var reward = REWARDS[mini(15,wins)]
	if run.mode!="endless" and wins>=15 and run.losses==0: reward+=300
	return reward

static func settle(profile: Dictionary, outcome: int) -> Dictionary:
	var run = profile.journey
	if run.is_empty() or run.stage!="ready": return {}
	var award = {"coins":0,"renown":0,"silver":0}
	run.turn += 1
	if outcome>0:
		run.wins += 1
		award.silver = purse_for(run.wins,run.elite)
		run.silver += award.silver
		run.reroll = 0
		run.stage = "pick" if run.cards.size()<CARDS.size() else "road"
		if run.stage=="road": run.elite = false
	elif outcome<0:
		run.losses += 1
		run.lives -= 1
	if run.mode=="endless":
		profile.records131.best = maxi(int(profile.records131.get("best",0)),run.wins)
	if run.wins>=15 and "shield_laurel" not in profile.owned:
		profile.owned.append("shield_laurel")
	if run.lives==0 or (run.wins>=15 and run.mode!="endless"):
		run.stage = "ended"
		var payout = payout_for(run,profile.records131,run.wins)
		if run.wins>=15 and run.losses==0:
			profile.records131["perfect"] = true
		if run.mode=="daily" and payout>0:
			profile.records131.paid_day = run.day
		run.payout = payout
		award.coins = payout
		run.silver = 0
		profile.coins += payout
	return award
