extends RefCounted
## HORSE-065: horse fatigue from load, build and effort. Pure functions so the
## match model, AI, HUD and tests share one source of truth.
##
## Game abstraction, not veterinary data: a mounted knight and kit are a large
## fraction of what a horse carries comfortably; heavier armour and a lighter
## (faster) horse both cost endurance. A tired horse cannot hold the gallop: the
## reachable speed falls smoothly instead of the old hard cut at 1% stamina.

const RIDER_KG = 72.0
const TACK_KG = 14.0
# Stamina per second. Drain applies while urged; recovery depends on how hard
# the horse is still working (cruising recovers slowly, standing quickly).
# PHYS-117: a fast horse must finish accelerating before it tires. The old
# speed/load/overload multipliers exhausted some real kits in two seconds.
# These are game pacing values, not equine physiology measurements.
const DRAIN = 29.5
# A moving horse recovers less than during the change of ends.
# Coasting at full speed returns only a third of that trot allowance.
const RECOVERY = 6.0
const REST_RECOVERY = 6.5
# Below this stamina the gallop ceiling starts to fall toward FLOOR.
const TIRED = 38.0
const FLOOR = .62

## EQUIP-066: real per-item weights (catalogue writes stats.<slot>_kg from
## data/equipment_weights_v066.json). The old tier formulas remain only as a
## fallback for stats built without the catalogue (tests, legacy dictionaries).
static func worn_kg(stats: Dictionary) -> float:
	# What the rider wears: body armour, helmet and shield.
	var armor = float(stats.get("armor_kg",7.0+3.6*float(stats.get("armor_tier",0))))
	var helmet = float(stats.get("helmet_kg",1.5+.8*float(stats.get("helmet_tier",0))))
	var shield = float(stats.get("shield_kg",3.0*float(stats.get("shield_capacity",78.0))/78.0))
	return armor+helmet+shield

static func load_kg(stats: Dictionary) -> float:
	var lance = float(stats.get("lance_kg",8.0*float(stats.get("reach",247.0))/247.0))
	return RIDER_KG+TACK_KG+worn_kg(stats)+lance+float(stats.get("caparison_kg",0.0))

# Rider encumbrance, EQUIP-066. Real field armour hardly slowed a mounted
# man-at-arms; these are deliberate game costs so that light armour is a
# skill choice rather than a strictly worse item (EQUIP066_RESEARCH.md D1).
const AGILITY_REFERENCE_KG = 21.0
const AGILITY_PER_KG = .015

static func agility(stats: Dictionary) -> float:
	# Lance redirection, shield (guard) moves and recovery of lance support.
	return clampf(1.0+AGILITY_PER_KG*(AGILITY_REFERENCE_KG-worn_kg(stats)),.82,1.15)

static func seat(stats: Dictionary) -> float:
	# A heavier armoured rider has more inertia in the saddle: harder to unhorse.
	return clampf(sqrt((RIDER_KG+worn_kg(stats))/96.0),.90,1.12)

static func capacity_kg(stats: Dictionary) -> float:
	# Steadier (heavier-boned) horses carry more; faster, lighter ones less.
	if stats.has("capacity_kg"): return maxf(1.0,float(stats.capacity_kg))
	return 128.0*pow(maxf(.5,float(stats.get("stability",1.0))),.9)/sqrt(maxf(.5,float(stats.get("speed",1.0))))

static func burden(stats: Dictionary) -> float:
	return load_kg(stats)/capacity_kg(stats)

static func drain_rate(stats: Dictionary) -> float:
	# Carrying capacity already penalizes a light, fast mount. Keep the
	# additional effort cost moderate instead of multiplying that penalty
	# three times. Endurance is an independent catalogue tradeoff; neither
	# price nor armour tier silently grants it to an otherwise perfect horse.
	var load_ratio=burden(stats)
	var over=maxf(0.0,load_ratio-1.0)
	return DRAIN*(.65+.35*load_ratio+.75*over)*pow(maxf(.5,float(stats.get("speed",1.0))),.8)/endurance(stats)

static func endurance(stats: Dictionary) -> float:
	# Older saves store equipment IDs, but scripted/legacy kits may omit the
	# new trait. Their neutral fallback keeps the same production code path.
	return clampf(float(stats.get("endurance",1.0)),.70,1.30)

static func urged_rate(stats: Dictionary, speed: float, gallop: float, trot: float) -> float:
	# Paying full gallop cost while starting, or while too tired to reach it,
	# made a slow approach drain even more stamina and slow the next pass again.
	# Urging always costs effort, including at zero speed; sustained full-speed
	# work still pays the full load/endurance-dependent rate. Game pacing only.
	var effort = clampf((speed-trot)/maxf(1.0,gallop-trot),0.0,1.0)
	return drain_rate(stats)*lerpf(.55,1.0,effort)

static func recovery_rate(stats: Dictionary, speed: float, gallop: float, trot: float) -> float:
	# Recovers fully while walking/trotting, only a third while still running fast.
	var effort = clampf((speed-trot)/maxf(1.0,gallop-trot),0.0,1.0)
	return RECOVERY*sqrt(endurance(stats))*clampf(1.25-.35*burden(stats),.55,1.15)*lerpf(1.0,.33,effort)

static func rest_rate(stats: Dictionary) -> float:
	# Between passes (re-rack and countdown): partial recovery only, so a long
	# match still wears the horse down.
	return REST_RECOVERY*sqrt(endurance(stats))*clampf(1.25-.35*burden(stats),.55,1.15)

static func load_speed_factor(stats: Dictionary) -> float:
	# EQUIP-066: steeper than HORSE-065 (.08): Bannerlord's lesson was that a
	# weight penalty too small to feel makes heavy kit a strict upgrade.
	# (balance066-tune01: .40 shifted AI commit timing more than it rewarded
	# the light rider; .20 keeps a felt but moderate gap.)
	return clampf(1.0+.20*(1.0-burden(stats)),.90,1.05)

## EQUIP-066 drive: the rider's OWN horse speed puts weight behind a couched
## lance. Closing speed already scales both riders' hits equally; this makes
## a fresher, faster horse pay off for its owner (1.0 at full gallop).
static func drive(own_speed: float, gallop: float) -> float:
	return clampf(.55+.45*own_speed/maxf(1.0,gallop),.6,1.06)

# A rolling approach lets the horse lengthen its stride. Only actual
# forward motion builds it. It decays when the rider returns to a trot.
# This is a pacing model, not an equine measurement.
const STRIDE_READY=0.94
static func stride_next(previous:float,speed:float,top:float,dt:float)->float:
	var run=smoothstep(.55,.81,speed/maxf(1.0,top))
	return clampf(previous+dt*lerpf(-.105*previous,.60,run),0.0,1.0)

static func stride_ceiling(stride:float)->float:
	return lerpf(.84,1.0,smoothstep(.33,STRIDE_READY,stride))

static func gallop_ceiling(stamina: float) -> float:
	# Fraction of the full gallop the horse can still reach.
	# Keep a visible step at the tired marker. A spent mount can still
	# canter, so running out never stalls an inexperienced rider mid-pass.
	if stamina>=TIRED:
		return 1.0
	return lerpf(FLOOR,TIRED_CEILING,clampf(stamina/TIRED,0.0,1.0))

const TIRED_CEILING = .90

# ---- EQUIP-139 rider arm fatigue (枪臂、盾臂) --------------------------------------
# Waving the lance and swinging the shield tire the arms; tired arms move the
# lance and shield more slowly until they rest. Game abstraction, tuned so that
# repeated large reversals cost substantially more than holding/adjusting aim.
const ARM_REST = 18.0        # per second between passes
const ARM_RECOVERY = 13.0    # per second after settling the weapon
const ARM_AIM_COST = 22.0    # per (rad/s above the free band) per lance-weight unit
const ARM_GUARD_COST = 19.0  # per full sweep with a mid-weight shield
const GUARD_REST_DELAY = .36

# The arms recover independently. A single committed switch is almost
# fresh. Reversing repeatedly slows the next traverse, never locks input.
static func guard_factor(reserve: float) -> float:
	return lerpf(.46,1.0,smoothstep(5.0,90.0,reserve))

static func arm_rate(stats: Dictionary, aim_speed: float, guard_speed: float) -> float:
	var work = 0.0
	if aim_speed>.25:
		work += (aim_speed-.25)*float(stats.get("lance_kg",5.0))*.2*ARM_AIM_COST
	if guard_speed>.10:
		var weight = sqrt(clampf(float(stats.get("shield_kg",3.5))/3.5,.49,2.25))
		work += (guard_speed-.10)*weight*ARM_GUARD_COST
	if work>.01:
		return -work
	return ARM_RECOVERY*clampf(agility(stats),.8,1.15)

static func arm_factor(arm: float) -> float:
	# 1.0 above 60%, about .72 at 30%, .55 when exhausted.
	return lerpf(.55,1.0,smoothstep(8.0,60.0,arm))

static func acceleration_factor(stats: Dictionary, stamina: float) -> float:
	return lerpf(.6,1.0,smoothstep(0.0,TIRED,stamina))*clampf(1.40-.45*burden(stats),.84,1.10)

static func fatigue(stamina: float) -> float:
	# 0 fresh .. 1 spent, for presentation (head carriage, breathing).
	return 1.0-smoothstep(5.0,TIRED,stamina)
