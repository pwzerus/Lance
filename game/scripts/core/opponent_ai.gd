extends RefCounted
## Decisions consume delayed visible poses. Difficulty never changes combat stats.
const Model = preload("res://scripts/core/joust_match.gd")
const NAMES = ["初学骑手","正规骑士","老练对手"]
# LEVEL-092 (user: "the normal AI is still too hard"): the middle column is
# eased. Normal sees later (.38 -> .48 s), thinks less often, commits its
# lance earlier (less last-moment correction), aims looser, chooses targets
# with more noise and sometimes raises the shield to the wrong line.
# Beginner and veteran columns are unchanged except veteran's rare misread.
const REACTION = [.72,.48,.20]
const THINK = [.78,.50,.22]
const ATTACK_COMMIT = [.85,.60,.30]
const DEFENSE_COMMIT = [.65,.42,.18]
const AIM_JITTER = [22.0,15.0,4.0]
const TARGET_NOISE = [.55,.55,.18]
const MISREAD = [0.0,.20,.05]
const EFFORT_FLOOR = [24.0,18.0,12.0]
const PRESSURE_GAP = [4200.0,3000.0,2400.0]
const GUARDS = [1.0,.43,0.0]
## LEVEL-092: optional continuous profile from a campaign level:
## skill (0..2: aim, target choice, commitment), awareness (0..2: reaction,
## thinking rate, reading the incoming lance), aggression (0..1: when to
## spur), head_bias (prefers the helm), feint (shows one line, then changes).
## Without a profile the integer difficulty behaves exactly as its column.
## FEEL-095 (user: "make the veteran aim smoothly so it stops unsettling
## itself"): FEEL-094 charges every abrupt change of lance, shield and lean to
## the rider's seat. The veteran re-aimed in steps every 0.22 s, swung the
## shield whenever the incoming line crossed a boundary and could flip its
## lean, so it unsettled itself (unsteady at hit p90 .32). A skilled rider now
## carries the lance point to the target along a critically damped path,
## keeps a shield line until another is clearly better and holds a decided
## lean for the pass. Blended in by skill/awareness 1.0 -> 1.6, so normal and
## lower riders are unchanged. QA only: false replays the FEEL-094 behaviour.
static var steady_tracking: bool = true
const STEADY_RANGE = Vector2(1.0,1.6)
const TRACK_OMEGA = 13.0
const GUARD_MARGIN = 16.0
var profile: Dictionary = {}
var elapsed = 0.0
var next_think = 0.0
var pass_id = -1
var history: Array[Dictionary] = []
var last_seen: Dictionary = {}
var guard = .43
var lean = .12
var target_y = -212.0
var zone = "body"
var committed = false
var defense_committed = false
var decision_count = 0
var last_observation_time = -1.0
var feinted = false
var preferred_guard = .43
var observed_attack_sum = 0.0
var observed_attack_count = 0
var aim_point = -212.0
var aim_point_velocity = 0.0
var guard_line = -1
var lean_back = false
var lesson_switched = false
var lesson_ready = false
var lesson_error = 0.0
# AI-135. The lesson observes actual, delayed tip positions at think cadence.
# One decision per approach; an early feint or a late change can beat it.
var watched_line135 = -1
var consecutive135 = 0
var chosen_guard135 = -1
var read_locked135 = false
var evade135 = false
# PERF-136. Once the defence commits, the normal reaction interval can
# outlast the approach. Remember sustained visible changes even when it
# is too late to move. Only the next pass may act on that information.
var late_line136:=-1
var late_since136:=-1.0
var learned_low136:=false
var expect_feint136:=false
# RIVAL-160. The last visible lance and shield line of each approach, kept for
# a rival's next meeting. Empty and unused for every other opponent.
var passes160:Dictionary={}

func _observe_pass160(model:JoustMatch,ai:Dictionary,enemy:Dictionary,seen:Dictionary)->void:
	if model.phase!="charge" or enemy.acted or enemy.get("ko",false):return
	var gap:=(float(enemy.x)-float(ai.x))*int(ai.direction)-Model.lance_length(enemy)-40.0
	if gap<0.0 or gap/maxf(100.0,float(ai.speed)+float(seen.speed))>.55:return
	var chest:float=Model.body_position(ai).y
	var line:=1
	if seen.tip<(Model.head_position(ai).y+chest)*.5:line=0
	elif seen.tip>(Model.flank_position(ai).y+chest)*.5:line=2
	var shield_line:=-1
	if float(seen.shield_hp)>0.0:
		shield_line=1
		if seen.shield<(seen.head+seen.body)*.5:shield_line=0
		elif seen.shield>(seen.flank+seen.body)*.5:shield_line=2
	passes160[pass_id]={"aim":line,"guard":shield_line}

func _remembered160(key:String)->int:
	return int(profile.get("remember160",{}).get(key,-1)) if pass_id==1 else -1

func _observe_finish136(seen:Dictionary)->void:
	if not seen.get("finish_window136",false):return
	var line:=int(seen.line135)
	if line!=late_line136:
		late_line136=line
		late_since136=float(seen.time)
	if float(seen.time)-late_since136>=.28:
		learned_low136=line==2


func _open_guard135() -> void:
	var opening = (int(profile.guard_lesson135)+pass_id-1)%GUARDS.size()
	# Only remember a line confirmed on the previous approach, never raw input.
	chosen_guard135 = watched_line135 if consecutive135>=2 else opening
	# A convincing high-to-low feint earns the next opening upstairs.
	# Do not change the first approach or infer intent from private controls.
	expect_feint136=pass_id>1 and learned_low136 and read_locked135 and watched_line135==0 and consecutive135>=2
	if expect_feint136:chosen_guard135=2
	late_line136=-1
	late_since136=-1.0
	learned_low136=false
	watched_line135 = -1
	consecutive135 = 0
	read_locked135 = false
	evade135 = false
	guard = GUARDS[chosen_guard135]

func _watch_guard135(seen: Dictionary, contact_time: float, unshielded: bool) -> void:
	if read_locked135 or not seen.get("approach135",false):return
	if expect_feint136 and not unshielded:
		read_locked135=true
		return
	if contact_time<1.50:
		read_locked135=true
		return
	var line = int(seen.line135)
	consecutive135 = consecutive135+1 if line==watched_line135 else 1
	watched_line135 = line
	if contact_time>float(profile.get("guard_reveal136",3.4)) or consecutive135<2:return
	# The first chapter keeps its clearly announced shield line. Once
	# the shield is gone, even the champion may lean away from a high line.
	if line==0 and (unshielded or float(profile.get("training",0.0))<.4):
		chosen_guard135=0
		evade135=unshielded
		read_locked135=true

## Extra observation delay from the helmet: 0 with an open face, ~0.15 s in a
## great helm (vision .50). ART-090.
static func vision_delay(stats: Dictionary) -> float:
	return (1.0-clampf(float(stats.get("helmet_vision",1.0)),0.0,1.0))*.30

func configure(level_profile: Dictionary) -> void:
	profile = level_profile.duplicate(true)

## Linear interpolation across the three difficulty columns (x in 0..2).
static func curve(table: Array, x: float) -> float:
	x = clampf(x,0.0,2.0)
	var low = mini(int(floor(x)),1)
	return lerpf(float(table[low]),float(table[low+1]),x-low)

func update(model: JoustMatch, index: int, difficulty: int, delta: float, rng: RandomNumberGenerator, practice: bool = false) -> Dictionary:
	difficulty = clampi(difficulty,0,2)
	var skill = clampf(float(profile.get("skill",difficulty)),0.0,2.0)
	var awareness = clampf(float(profile.get("awareness",difficulty)),0.0,2.0)
	var training=clampf(float(profile.get("training",0.0)),0.0,1.0)
	var reaction = curve(REACTION,awareness)+.35*training
	var ai = model.fighters[index]
	var enemy = model.fighters[1-index]
	if pass_id!=model.pass_number:
		if observed_attack_count>0 and awareness>=.5:
			preferred_guard = GUARDS[clampi(roundi(observed_attack_sum/observed_attack_count),0,2)]
		pass_id = model.pass_number
		elapsed = 0
		next_think = reaction+vision_delay(ai.stats)
		history.clear()
		last_seen.clear()
		last_observation_time = -1.0
		committed = false
		defense_committed = false
		feinted = false
		observed_attack_sum = 0
		observed_attack_count = 0
		guard = preferred_guard
		if training>=.8:guard=1.0
		zone = "body"
		lean = .12
		target_y = Model.body_position(enemy).y
		aim_point = target_y
		aim_point_velocity = 0.0
		guard_line = -1
		lean_back = false
		lesson_switched=false
		lesson_ready=false
		lesson_error=0.0
		if profile.has("guard_lesson135"):_open_guard135()
		if _remembered160("aim")>=0:
			chosen_guard135=_remembered160("aim")
			guard=GUARDS[chosen_guard135]
			guard_line=chosen_guard135
	var steady_aim = smoothstep(STEADY_RANGE.x,STEADY_RANGE.y,skill) if steady_tracking else 0.0
	var steady_read = smoothstep(STEADY_RANGE.x,STEADY_RANGE.y,awareness) if steady_tracking else 0.0
	elapsed += delta
	history.append({"time":elapsed,"head":Model.head_position(enemy).y,"body":Model.body_position(enemy).y,
		"flank":Model.flank_position(enemy).y,"shield":Model.shield_position(enemy).y,"shield_hp":enemy.shield,
		"tip":Model.tip_position(enemy).y,"speed":enemy.speed,"lean":enemy.lean})
	if profile.has("remember160"):_observe_pass160(model,ai,enemy,history.back())
	if profile.has("guard_lesson135"):
		# Compare the visible point and the defender at the SAME instant.
		# Sample the display, never the commanded aim or a future collision.
		var sample:Dictionary=history.back()
		sample.approach135=model.phase=="charge"
		var chest_y=Model.body_position(ai).y
		var top=(Model.head_position(ai).y+chest_y)*.5
		var bottom=(Model.flank_position(ai).y+chest_y)*.5
		sample.line135=0 if sample.tip<top else (2 if sample.tip>bottom else 1)
		if profile.get("guard_memory136",false) and sample.approach135:
			var gap136:float=(float(enemy.x)-float(ai.x))*int(ai.direction)-Model.lance_length(ai)-40.0
			var eta136:float=gap136/maxf(100.0,float(ai.speed)+float(sample.speed))
			sample.finish_window136=eta136>.08 and eta136<1.65
	# ART-090: a closed helm narrows sight; the rider sees the opponent's line
	# later (equipment effect, same for every difficulty, not a stat cheat).
	var cutoff = elapsed-reaction-vision_delay(ai.stats)
	while history.size()>1 and float(history[1].time)<=cutoff:
		history.pop_front()
	if profile.get("guard_memory136",false) and float(history[0].time)<=cutoff:
		_observe_finish136(history[0])
	var distance = absf(float(ai.x)-float(enemy.x))
	var approaching = (float(enemy.x)-float(ai.x))*int(ai.direction)>0
	var closing_speed = maxf(100,float(ai.speed)+float(last_seen.get("speed",Model.TROT_SPEED)))
	var contact_time = maxf(0,(distance-Model.lance_length(ai)-40)/closing_speed)
	if model.phase=="charge" and approaching:
		committed = committed or contact_time<curve(ATTACK_COMMIT,skill)+.65*training
		defense_committed = defense_committed or contact_time<curve(DEFENSE_COMMIT,awareness)+.70*training
	if elapsed>=next_think and not history.is_empty() and float(history[0].time)<=cutoff:
		last_seen = history[0].duplicate()
		last_observation_time = last_seen.time
		next_think = elapsed+(curve(THINK,awareness)+.25*training)*rng.randf_range(.92,1.08)
		decision_count += 1
		if not committed:
			var desired_zone = _choose_target(last_seen,skill,rng)
			if training>=.8:desired_zone="body"
			var lesson=str(profile.get("attack_lesson",""))
			if not lesson.is_empty():
				var lines: Array=profile.get("lesson_lines",["body","flank","head"])
				var final_line=str(lines[(pass_id-1+int(profile.get("lesson_offset",0)))%lines.size()])
				var change_pass=pass_id in profile.get("lesson_change_passes",[1,2,3])
				if lesson=="change_once" and change_pass and not lesson_switched:
					# Change only with ample remaining travel. If a slow think/frame
					# skips the window, retain the shown line rather than a late flick.
					var commit_at=curve(ATTACK_COMMIT,skill)+.65*training
					if contact_time<=2.8 and contact_time>=maxf(1.8,commit_at+.9):lesson_switched=true
					desired_zone=final_line if lesson_switched else ("head" if final_line!="head" else "flank")
				else:desired_zone=final_line
			# A veteran may deliberately show a high line before moving once to
			# an exposed lower line. The actual weapon still obeys player limits.
			if lesson.is_empty() and bool(profile.get("feint",skill>=1.75)) and distance>1800:
				desired_zone = "head" if pass_id%2==1 else "body"
			if zone!=desired_zone and distance<1600:
				feinted = true
			if not lesson.is_empty():
				if not lesson_ready or zone!=desired_zone:
					lesson_error=rng.randf_range(-1,1)*curve(AIM_JITTER,skill)
					lesson_ready=true
				zone=desired_zone
				target_y=float(last_seen[zone])+lesson_error
			else:
				zone = desired_zone
				target_y = float(last_seen[zone])+rng.randf_range(-1,1)*curve(AIM_JITTER,skill)
		if not defense_committed:
			var incoming = float(last_seen.tip)
			var options = [Model.head_position(ai).y,Model.body_position(ai).y,Model.flank_position(ai).y]
			var nearest = 0
			for i in range(1,3):
				if absf(options[i]-incoming)<absf(options[nearest]-incoming):
					nearest = i
			# FEEL-095: keep the current shield line unless another is clearly
			# closer, so a lance tip hovering on a boundary no longer swings it.
			var held = nearest
			if guard_line>=0 and absf(options[guard_line]-incoming)<absf(options[nearest]-incoming)+GUARD_MARGIN*steady_read:
				held = guard_line
			# He expects last time's line and needs clearer evidence to leave it.
			var expected160=_remembered160("aim")
			if expected160>=0 and absf(options[expected160]-incoming)<absf(options[nearest]-incoming)+30.0:
				held=expected160
			guard_line = held
			if profile.has("guard_lesson135"):
				_watch_guard135(last_seen,contact_time,float(ai.shield)<=0.0)
			elif awareness<.5:
				guard = .43 if pass_id%2==1 else 1.0
			else:
				# LEVEL-092: a less aware rider sometimes reads the line wrong.
				var raised = held
				if rng.randf()<curve(MISREAD,awareness):
					raised = 1 if held!=1 else (0 if rng.randf()<.5 else 2)
				guard = GUARDS[raised]
			if distance<1500:
				observed_attack_sum += nearest
				observed_attack_count += 1
			# FEEL-095: a steady rider who has decided to sit back for this pass
			# stays back instead of flipping with every read.
			lean_back = (lean_back and steady_read>.5) or (bool(profile.get("head_evade",true)) and awareness>=1.75 and nearest==0 and distance<1100)
			lean = -.65 if lean_back else clampf(float(profile.get("braced_lean",.18)),0.0,.6)
	# Opening opponents show a repeatable shield line instead of mirroring
	# the player's attack. The actual shield still moves through set_controls.
	if profile.has("guard_lesson135"):
		guard=GUARDS[chosen_guard135]
		# With no shield left, sit back against a sustained high approach.
		# Start well before contact. The normal lean motor and seat costs
		# still apply; changing to the exposed lower line remains possible.
		if evade135:lean=-.72
	elif training>=.8:
		guard=1.0
	elif training>=.4:
		guard=GUARDS[(pass_id-1)%GUARDS.size()]
	if practice:
		guard = GUARDS[(model.pass_number-1)%3]
		lean = 0
		zone = "body"
		target_y = float(last_seen.get("body",Model.body_position(enemy).y))+18
	# FEEL-095: the lance point follows the chosen target along a critically
	# damped path (no steps), blended in by skill. Fixed 1/120 s substeps.
	var remaining = clampf(delta,0.0,.25)
	while remaining>.000001:
		var dt = minf(remaining,1.0/120.0)
		aim_point_velocity += (TRACK_OMEGA*TRACK_OMEGA*(target_y-aim_point)-2.0*TRACK_OMEGA*aim_point_velocity)*dt
		aim_point += aim_point_velocity*dt
		remaining -= dt
	var aimed_y = lerpf(target_y,aim_point,steady_aim)
	var aim = Model.aim_for_height122(ai,aimed_y)
	# Reserve a finishing effort with the same stamina rules as the player.
	# Hysteresis prevents per-frame spur toggling at the exhaustion boundary.
	var effort_floor = curve(EFFORT_FLOOR,skill) if bool(ai.boost) else 55.0
	# React to the opponent's observed approach, not a universal late-sprint
	# marker. Normal opponents alternate pressure and measured approaches.
	# LEVEL-092: a level's aggression moves the spur point (0 waits, 1 rushes).
	var base_gap = lerpf(2200.0,4600.0,clampf(float(profile.aggression),0.0,1.0)) if profile.has("aggression") else PRESSURE_GAP[difficulty]
	var pressure_gap = base_gap+(450.0 if pass_id%2==1 else -250.0)
	var rush_seen = float(last_seen.get("speed",0))>Model.GALLOP_SPEED*.82
	var closing_window = contact_time<3.0 and rush_seen
	# Skilled riders were spending the shorter stamina bar before the
	# crossing and then trotting through contact. Budget a finishing run
	# with this rider's own gear and the last observed pace. Do not read
	# the other player's controls or current stamina.
	var planning = smoothstep(1.0,1.68,skill)
	if planning>0.0 and not practice:
		var full_speed=Model.GALLOP_SPEED*float(ai.stats.get("speed",1.0))*Model.Condition.load_speed_factor(ai.stats)
		var budget=(100.0-Model.Condition.TIRED)/maxf(1.0,Model.Condition.drain_rate(ai.stats))
		var finish_time=clampf(budget,.95,2.60)
		var seen_speed=clampf(float(last_seen.get("speed",Model.TROT_SPEED)),100.0,630.0)
		var costed_gap=(full_speed+seen_speed)*finish_time+Model.lance_length(ai)
		var timing=clampf(pressure_gap/3600.0,.8,1.15)
		var finish_gap=clampf(costed_gap*timing,1150.0,2550.0)
		pressure_gap=lerpf(pressure_gap,minf(pressure_gap,finish_gap),planning)
		closing_window=closing_window and contact_time<lerpf(3.0,finish_time,planning)
	var boost = (distance<pressure_gap or closing_window) and float(ai.stamina)>effort_floor
	if planning>0.0 and not approaching:boost=false
	var pace_ease=maxf(training,clampf(float(profile.get("pressure_ease",0.0)),0.0,1.0))
	if pace_ease>0:
		# Gentle opponents urge/release the same horse as the player. No direct
		# velocity write or altered acceleration. A broad speed band avoids
		# per-frame spur chatter; the first three simply ride at a walk/trot.
		var pace=lerpf(Model.GALLOP_SPEED,Model.TROT_SPEED,pace_ease)*float(ai.stats.get("speed",1.0))*Model.Condition.load_speed_factor(ai.stats)
		boost=boost and pace_ease<.99 and float(ai.speed)<pace+(35.0 if bool(ai.boost) else -35.0)
	if practice:
		boost = distance>1200
	# Explicit entry-tier lesson: show an open torso and carry the lance high
	# during the announced defensive passes. Other profiles always attack.
	# This changes the opponent's action, not HP, contact or break rules.
	if profile.has("attack_passes") and pass_id not in profile.attack_passes:
		# The raised practice lance can otherwise dip when hit and score
		# during a defence-only round. The normal rerack restores the
		# attack opportunity. The rider still aims and blocks physically.
		ai.acted=true
		aim=-.68
		zone="withheld"
	model.set_controls(index,aim,lean,boost,delta,guard)
	return {"zone":zone,"guard":guard,"lean":lean,"target_y":target_y,"committed":committed,"decisions":decision_count,"observation_age":elapsed-last_observation_time}

func _choose_target(seen: Dictionary, skill: float, rng: RandomNumberGenerator) -> String:
	if skill<.5:
		return "body" if pass_id%2==1 else "head"
	var best_zone = "body"
	var best_score = -INF
	var head_bias = float(profile.get("head_bias",0.0))
	for candidate in ["head","body","flank"]:
		var separation = absf(float(seen[candidate])-float(seen.shield))
		var exposure = clampf((separation-28)/42,0,1) if float(seen.shield_hp)>0 else 1.0
		var score = exposure*2.5+({"head":.35+head_bias,"body":.15,"flank":.05}[candidate])+rng.randf_range(0,curve(TARGET_NOISE,skill))
		if _remembered160("guard")>=0 and candidate==["head","body","flank"][_remembered160("guard")]:score-=.9
		if score>best_score:
			best_score = score
			best_zone = candidate
	return best_zone
