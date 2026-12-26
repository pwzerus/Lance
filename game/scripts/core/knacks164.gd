extends RefCounted
## ROUTE-164. Expedition cards that change how a bout is ridden instead of
## adding a flat bonus. Each names something the rider does or suffers. The
## group only picks the badge and which half of the deck a quest draws from,
## so two quests differ. ROUTE-166: players are never asked to learn groups,
## and every condition is one that ordinary bouts meet (a broken shield is not).
## A fighter without these cards never enters any branch below.
const DRAWN = ["last","hold","ride","line"]
const CARDS = {
	"fury":"last","shatter":"last","freehand":"last","grudge":"last",
	"riposte":"hold","mend":"hold","anchor":"hold","squire":"hold",
	"opener":"ride","breath":"ride","closer":"ride","fresh":"ride",
	"feint":"line","focus":"line","splinter":"line","helm":"line",
	"oath":"any","adept":"any"}
const FURY = .35
const RIPOSTE = .22
const OPENER = [.28,-.06]
const CLOSER = .35
const FRESH = .18
const FRESH_AT = 50.0
const FEINT = .22
const FOCUS = .24
const GRUDGE = .0035 # per point of health lost: 7% for every 20
const BREATH = 30.0
const MEND = .30
const ANCHOR = .82
const ANCHOR_LEAN = .25
const OATH_AT = .62
const OATH_TO = .40
const CHARM = .50
const BEHIND = .25
const LAST_PASS = 3

static func begin(fighter: Dictionary) -> void:
	if fighter.stats.get("knacks164",[]).is_empty(): return
	fighter.knack164 = {"zone":"","riposte":false,"fury":false,"behind":false,"charm":true,"oath":true}

static func has(fighter: Dictionary, key: String) -> bool:
	return fighter.has("knack164") and key in fighter.stats.knacks164

## Read before the batch, like every other condition of a strike.
static func watch(fighters: Array) -> void:
	for i in range(2):
		if fighters[i].has("knack164"): fighters[i].knack164.behind = int(fighters[i].score)<int(fighters[1-i].score)

## Conditional gains that this strike has earned: {card: share of impact}.
static func gains(fighter: Dictionary, zone: String, pass_number: int) -> Dictionary:
	var found = {}
	if not fighter.has("knack164"): return found
	var memory: Dictionary = fighter.knack164
	if has(fighter,"fury") and memory.fury: found.fury = FURY
	if has(fighter,"riposte") and memory.riposte: found.riposte = RIPOSTE
	if has(fighter,"freehand") and memory.behind: found.freehand = BEHIND
	if has(fighter,"opener"): found.opener = OPENER[0] if pass_number==1 else OPENER[1]
	if has(fighter,"closer") and pass_number>=LAST_PASS: found.closer = CLOSER
	if has(fighter,"fresh") and float(fighter.stamina)>=FRESH_AT: found.fresh = FRESH
	if has(fighter,"grudge") and float(fighter.hp)<100.0: found.grudge = (100.0-float(fighter.hp))*GRUDGE
	if zone!="" and memory.zone!="":
		if has(fighter,"feint") and zone!="shield" and zone!=memory.zone: found.feint = FEINT
		if has(fighter,"focus") and zone==memory.zone: found.focus = FOCUS
	return found

## Read once per batch, before either simultaneous strike is applied.
static func strike(fighter: Dictionary, contact: Dictionary, pass_number: int) -> float:
	var found = gains(fighter,str(contact.zone),pass_number)
	if found.is_empty(): return 1.0
	var total = 0.0
	var told = []
	var swell = 1.5 if has(fighter,"adept") else 1.0
	for key in found:
		total += found[key]*(swell if found[key]>0 else 1.0)
		if found[key]>=.01: told.append(key)
	if not told.is_empty(): contact["knacks164"] = told
	contact["knack_share164"] = total
	return 1.0+clampf(total,-.30,1.20)

static func points(fighter: Dictionary, contact: Dictionary, zone: String, glanced: bool, broke: bool, score: int) -> int:
	if glanced or not fighter.has("knack164"): return score
	if has(fighter,"helm"):
		if zone=="head":
			score += 1
			_tell(contact,"helm")
		elif zone=="shield": score = 1 if broke else 0
	if has(fighter,"splinter") and broke:
		score += 1
		_tell(contact,"splinter")
	return score

## The first blow of the bout past the shield, for the rider who takes it.
static func spare(fighter: Dictionary, contact: Dictionary, damage: float) -> float:
	if not has(fighter,"shatter") or not fighter.knack164.charm or str(contact.zone)=="shield": return damage
	fighter.knack164.charm = false
	contact["saved164"] = "shatter"
	return damage*CHARM

## The saddle's share of a blow, for the rider who takes it.
static func seat(fighter: Dictionary, contact: Dictionary, load: float, threshold: float) -> float:
	if not fighter.has("knack164"): return load
	if has(fighter,"anchor") and float(fighter.lean)>=ANCHOR_LEAN: load *= ANCHOR
	if has(fighter,"oath") and fighter.knack164.oath and load>threshold*OATH_AT:
		fighter.knack164.oath = false
		load = threshold*OATH_TO
		contact["saved164"] = "oath"
	return load

## After both the blow and its score are settled.
static func settle(attacker: Dictionary, defender: Dictionary, contact: Dictionary) -> void:
	if attacker.has("knack164"):
		attacker.knack164.zone = str(contact.zone)
		attacker.knack164.riposte = false
		attacker.knack164.fury = false
		if has(attacker,"breath"): attacker.stamina = minf(100.0,float(attacker.stamina)+BREATH)
	if defender.has("knack164"): defender.knack164["riposte" if str(contact.zone)=="shield" else "fury"] = true

## Between passes. Returns the card that visibly changed the shield, or "".
static func rerack(fighter: Dictionary, pass_number: int) -> String:
	if not fighter.has("knack164"): return ""
	var full = float(fighter.stats.get("shield_capacity",78.0))
	if has(fighter,"squire") and pass_number==LAST_PASS and float(fighter.shield)<full:
		fighter.shield = full
		return "squire"
	if has(fighter,"mend") and float(fighter.shield)>0.0 and float(fighter.shield)<full:
		fighter.shield = minf(full,float(fighter.shield)+full*MEND)
		return "mend"
	return ""

static func _tell(contact: Dictionary, key: String) -> void:
	contact["knacks164"] = contact.get("knacks164",[])+[key]

## Cards whose condition is already met before this charge.
static func armed(fighter: Dictionary, pass_number: int) -> Array:
	var found = gains(fighter,"",pass_number)
	return found.keys().filter(func(key):return found[key]>=.01)
