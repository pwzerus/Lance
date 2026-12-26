extends RefCounted
## LEVEL-167. House rules for bouts 81 to 200. Each binds both riders alike and
## is told before the bout. None is hidden, and none touches bouts 1 to 80.
const PASSES = 3
const THIN = 60.0 # one or two square blocks
const LEAD = 2
# short: battle notice. text: level page and chapter heading.
const RULES = {
	"thin":["盾很薄","双方都用薄盾，硬接一两枪就会碎"],
	"swift":["马更快","双方的马都更快，留给瞄准和换盾的时间更少"],
	"heavy":["枪更重","双方的枪都更重，每一枪伤害 +20%"],
	"tired":["马容易累","双方的马力都掉得更快，要省着催马"],
	"single":["只比一轮","只跑一轮，打完就定胜负"],
	"long":["连比五轮","一场跑五轮，别太早拼光马力"],
	"openline":["打盾不得分","打在盾上不得分，要打对手露出来的地方"],
	"behind":["对手先得 2 分","开场对手先得 2 分，你要追回来"]
}

static func text(keys: Array) -> String:
	return "；".join(keys.map(func(key):return RULES[key][1]))

static func notice(keys: Array) -> String:
	return "本场规矩 · "+shorts(keys)

static func shorts(keys: Array) -> String:
	return " · ".join(keys.map(func(key):return RULES[key][0]))

## A war bout is settled by wounds, so rules about points mean nothing there.
static func scored(keys: Array) -> bool:
	return "openline" in keys or "behind" in keys

static func fit(stats: Dictionary, keys: Array) -> Dictionary:
	var out = stats.duplicate(true)
	if "thin" in keys: out["shield_capacity"] = minf(THIN,float(out.get("shield_capacity",78.0)))
	if "swift" in keys: out["speed"] = float(out.get("speed",1.0))*1.12
	if "heavy" in keys: out["power"] = float(out.get("power",1.0))*1.20
	if "tired" in keys: out["endurance"] = float(out.get("endurance",1.0))*.70
	return out

static func begin(model, keys: Array) -> void:
	if "single" in keys: model.max_passes167 = 1
	if "long" in keys: model.max_passes167 = 5
	model.shield_scores167 = "openline" not in keys
	if "behind" in keys: model.fighters[1].score = LEAD
