extends RefCounted
## Observe production motion and resolved contacts, never manufacture a hit.
const Model = preload("res://scripts/core/joust_match.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")
const TITLES = ["催马提速","松手收速","调枪后稳住","举盾护头","前倾再回正","完成一次接触","实击露出的胸腹","格挡后保持骑乘"]
const SUPPORT_REQUIRED122 = .55
var step = 0
var first_step = 0
var hold = 0.0
var initialized = false
var peak_speed = 0.0
var cruise = 210.0
var initial_aim = 0.0
var initial_revision = 0
var moved_aim = false
var leaned = false
var last_contact: Dictionary = {}
var last_block: Dictionary = {}
var last_solid: Dictionary = {}
var block_pending = false
var support_verified = false
var block_failure = ""

func complete() -> bool: return step >= TITLES.size()
func coach_attacks() -> bool: return step>=7
func combat_verified() -> bool:
	return complete() and support_verified and not last_solid.is_empty() and not last_block.is_empty()

func begin_attempt(fighter: Dictionary = {}) -> void:
	initialized = false
	hold = 0.0
	moved_aim = false
	leaned = false
	peak_speed = 0.0
	# A new match cannot inherit an unresolved block from the previous body.
	block_pending = false
	if not fighter.is_empty(): _prime(fighter,{})

func _prime(fighter: Dictionary, controls: Dictionary) -> void:
	initialized = true
	peak_speed = float(fighter.speed)
	initial_aim = float(fighter.aim)
	initial_revision = int(controls.get("aim_revision",0))
	cruise = Model.TROT_SPEED*float(fighter.stats.get("speed",1.0))*Condition.load_speed_factor(fighter.stats)

func _advance(fighter: Dictionary, controls: Dictionary) -> void:
	step += 1
	begin_attempt()
	_prime(fighter,controls)

func observe(fighter: Dictionary, phase: String, delta: float, controls: Dictionary, events: Array) -> void:
	if complete() or delta<=0.0: return
	# A contact can end a match on this tick; examine it before phase gating.
	if step in [5,6,7]:
		for event in events:
			if event.get("type","")!="hit": continue
			if step in [5,6] and int(event.attacker)==0:
				last_contact = event.duplicate(true)
				# This lesson teaches an opening around the raised shield. A
				# scoring shield/head hit is still valid combat, but not this task.
				var solid=event.get("zone","") in ["body","flank"] and not bool(event.get("glanced",false)) and float(event.get("damage",0))>=Model.ATTAINT_DAMAGE
				if step==5 or solid:
					if step==6:last_solid=event.duplicate(true)
					_advance(fighter,controls)
					return
			if step==7 and int(event.attacker)==1 and event.get("zone","")=="shield":
				last_block = event.duplicate(true)
				block_failure = "unbraced" if float(fighter.get("lean",0))<.25 else ""
				block_pending = block_failure.is_empty()
				# Interception is not proof of a supported rider. The body's
				# response develops on later physics ticks, after the hit event.
	if step==7:
		if _cannot_continue(fighter):
			if block_pending or not last_block.is_empty(): block_failure = "unseated"
			block_pending = false
		elif block_pending and phase=="turn" and _supported(fighter):
			_confirm_block(fighter,controls)
			return
		elif block_pending and phase=="ready":
			# Reracking creates fresh support. It must not retroactively pass
			# a previous exchange that never recovered its seated support.
			block_pending = false
			block_failure = "unsupported"
	if phase!="charge" or bool(fighter.ko):
		hold = 0.0
		if step==1: peak_speed=0.0
		return
	if not initialized:
		_prime(fighter,controls)
	peak_speed = maxf(peak_speed,float(fighter.speed))
	var held = bool(controls.get("boost",false))
	match step:
		0:
			hold = hold+delta if held else 0.0
			if hold>=.8 and float(fighter.speed)>=cruise+75.0: _advance(fighter,controls)
		1:
			hold = hold+delta if not held and peak_speed>=cruise+55.0 else 0.0
			if hold>=.55 and float(fighter.speed)<=peak_speed-25.0: _advance(fighter,controls)
		2:
			if int(controls.get("aim_revision",0))>initial_revision and absf(float(fighter.aim)-initial_aim)>.12: moved_aim = true
			var settled = moved_aim and float(fighter.aim_velocity)<.18 and absf(float(fighter.aim)-float(controls.get("aim",0.0)))<.04 and float(fighter.lance_stability)>.6
			hold = hold+delta if settled else 0.0
			if hold>=.35: _advance(fighter,controls)
		3:
			hold = hold+delta if int(controls.get("guard",1))==0 and float(fighter.guard)>.92 else 0.0
			if hold>=.20: _advance(fighter,controls)
		4:
			if float(controls.get("lean",0.0))>.3 and float(fighter.lean)>.35: leaned = true
			hold = hold+delta if leaned and absf(float(fighter.lean))<.12 and absf(float(controls.get("lean",0.0)))<.1 else 0.0
			if hold>=.25: _advance(fighter,controls)

func _cannot_continue(fighter: Dictionary) -> bool:
	return bool(fighter.get("ko",false)) or bool(fighter.get("unseated",false)) or bool(fighter.get("dead",false)) or bool(fighter.get("unconscious",false))

func _supported(fighter: Dictionary) -> bool:
	return not _cannot_continue(fighter) and float(fighter.get("seat_support",1.0))>=SUPPORT_REQUIRED122

func _confirm_block(fighter: Dictionary, controls: Dictionary) -> void:
	support_verified = true
	block_failure = ""
	_advance(fighter,controls)

func finish_attempt(fighter: Dictionary) -> void:
	# Called by Main only after Battle's terminal physics presentation ends.
	# The last pass has no "turn" phase, so use its actual surviving body.
	if step!=7 or not block_pending: return
	if _supported(fighter):
		_confirm_block(fighter,{})
	else:
		block_pending = false
		block_failure = "unseated" if _cannot_continue(fighter) else "unsupported"

func block_feedback() -> String:
	if support_verified: return "盾接住来枪，交错后仍保持骑乘。"
	if block_pending: return "盾已接住；保持前倾，等本轮交错结束。"
	if block_failure=="unseated": return "盾接住了，但身体未稳住；下次提前前倾，减少急摆。"
	if block_failure=="unsupported": return "盾接住了，支撑仍未恢复；下次提前前倾稳坐。"
	if block_failure=="unbraced": return "盾接住了，但未提前前倾；下一轮练习支撑。"
	return ""

# Cue a finishing run only in the two offensive lessons. The rider still
# chooses when to spur, and the contact checks above use full match rules.
const FINISH_GAP139 = 1650.0

func instruction(mouse_only: bool = false, coach_waiting: bool = false, touch: bool = false, gap: float = -1.0, reserve: float = 100.0) -> String:
	if complete(): return "练习完成 · 已完成攻防练习，可返回营地挑战竞技场。"
	var text = [
		"按住左键或空格，等马匹逐步提速。",
		"松开催马，让马匹自然收速。",
		"上下移动鼠标调枪，再停手等枪线稳住。",
		"点击「护头」，等盾牌抬到头部。" if mouse_only else "按 1 或点击「护头」，等盾牌抬到头部。",
		"滚轮向上前倾，再按中键回正。" if mouse_only else "按住 W 前倾，再松开回正。",
		"先稳住枪线，等冲刺提示再催马，命中盾或胸。",
		"教练护头：把枪线压到露出的胸腹，提前稳住，完成一次实击。",
		"教练瞄胸：点击「护胸」，滚轮向上前倾支撑，挡住来枪。" if mouse_only else "教练瞄胸：按 2 护胸，同时按住 W 前倾支撑，挡住来枪。"
	][step]
	if touch:
		match step:
			0: text="按住赛道左侧催马，等坐骑提速。"
			2: text="在右侧上下滑动调枪，再停手稳住枪线。"
			3: text="轻触「护头」，等盾牌抬到头部。"
			4: text="在左侧向上滑动前倾，松手回正。"
			7: text="轻触「护胸」，再在左侧上滑前倾，挡住来枪。"
	if step==1 and peak_speed<cruise+55.0: text = "先再次催马提速，再松手感受收速。"
	if step==7 and coach_waiting: text="本轮教练收枪；下一轮开始瞄胸出枪，提前护胸并前倾支撑。"
	if step==7 and not block_feedback().is_empty(): text=block_feedback()
	if step==6 and not last_contact.is_empty():
		if last_contact.get("glanced",false):text="上一枪擦过：改瞄露出的胸腹，提前稳住枪尖。"
		elif last_contact.get("zone","")=="shield":
			text="这一枪有效命中盾牌；本项练习目标是露出的胸腹，下一轮压低枪线。" if float(last_contact.get("impulse",0))>=22 else "上一枪先碰到盾：改瞄露出的胸腹，提前稳枪。"
		elif last_contact.get("zone","") not in ["body","flank"]:text="本项练习目标是露出的胸腹；下一轮压低枪线，提前稳枪。"
		elif float(last_contact.get("support",1))<.70:text="上一枪未稳住：提前调枪，接近时只作小幅修正。"
		elif float(last_contact.get("damage",0))<Model.ATTAINT_DAMAGE:text="上一枪轻触，先回力，见冲刺提示再催马。"
	if step in [5,6] and gap>0:
		var aim = "瞄准盾心或胸口" if step==5 else "压枪瞄准盾下胸腹"
		if gap>FINISH_GAP139:
			text = "松开催马，留力冲刺 · "+aim
		elif gap>520:
			text = ("现在按住催马 · " if reserve>12 else "马力不足，稳枪迎击 · ")+aim
		else:
			text = "稳住枪线 · "+aim
	return "%s %d/%d · %s" % ["专项" if first_step>0 else "练习",step-first_step+1,TITLES.size()-first_step,text]
