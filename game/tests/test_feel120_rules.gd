extends SceneTree
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const Free=preload("res://scripts/core/free_duel120.gd")
const Guide=preload("res://scripts/core/practice_guide.gd")
const Feedback=preload("res://scripts/core/contact_feedback.gd")
const Cues=preload("res://scripts/visual/combat_cues.gd")
const Status=preload("res://scripts/ui/combat_status098.gd")
var failures=[]
var checks=0
func check(value:bool,reason:String)->void:
	checks+=1
	if not value:failures.append(reason)
func _initialize()->void:call_deferred("run")
func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var profile=state.default_profile()
	profile.renown=165
	profile.equipped.merge({"armor":"de_armor_0","helmet":"fr_helmet_1","horse":"horse_cob","lance":"lance_long","shield":"shield_basic"},true)
	for id in profile.equipped.values():
		if id not in profile.owned:profile.owned.append(id)
	profile.settings.erase("free_difficulty")
	var loaded=state.sanitize(profile)
	check(loaded.equipped==profile.equipped,"Migration changed owned/equipped items")
	check(Free.difficulty(loaded)==0,"Legacy save must start at visible novice recommendation")
	for difficulty in range(4):
		loaded.settings.free_difficulty=difficulty
		var again=state.sanitize(loaded)
		check(Free.difficulty(again)==difficulty,"Four-level choice did not survive sanitize")
		check(Free.opponent_era(state.items,again)<=(1 if difficulty==3 else 0),"Renown alone upgraded the reported early kit")
		check(Free.ai_profile(again).skill<=2 and Free.ai_profile(again).awareness<=2,"Free AI profile outside campaign curve domain")
	check(preload("res://scripts/core/opponent_ai.gd").NAMES.size()==3,"Campaign difficulty table changed")
	var stats=Catalogue.stats(state.items,profile.equipped)
	var continuity=0.0;var tip_error=0.0;var stub_error=0.0
	for side in range(2):
		var model=Model.new("arena",stats,stats,12021)
		var f:Dictionary=model.fighters[side]
		f.erase("_body_pose115")
		for command in [-.68,-.35,0.0,.35,.58]:
			f.aim=command;f.broken=false
			var vector=Model.lance_projected_vector120(f,command)
			check(absf(vector.y-sin(command)*Model.lance_length(f))<.001,"Commanded tip height changed under projection")
			var tip=Model.hand_position(f)+Vector2(cos(Model.lance_render_angle(f))*int(f.direction),sin(Model.lance_render_angle(f)))*Model.lance_render_length(f)
			tip_error=maxf(tip_error,tip.distance_to(Model.tip_position(f)))
			f.broken=true
			stub_error=maxf(stub_error,(vector*66.0/float(f.stats.reach)).distance_to(Model.lance_projected_vector120(f,command)))
			f.broken=false
			var previous=Model.lance_projected_vector120(f,command-PI)
			for i in range(1,721):
				var point=Model.lance_projected_vector120(f,command-PI+TAU*i/720.0)
				continuity=maxf(continuity,point.distance_to(previous));previous=point
	check(tip_error<.001,"Rendered endpoint differs from sweep endpoint")
	check(stub_error<.001,"Breaking changes the shaft ray")
	check(continuity<3.4,"Recoiling shaft flips at vertical")
	var mirror=[]
	for side in range(2):
		var model=Model.new("arena",stats,stats,12022)
		for f in model.fighters:f.speed=480;f.lance_stability=1;f.lean=0
		var d=model.fighters[1-side]
		var event={"type":"hit","attacker":side,"defender":1-side,"zone":"shield","speed":960.0,"position":Model.shield_position(d),"shield_region":"center","eccentricity":0.0,"lever":0.0,"combat_elevation":0.0,"shaft_alignment":1.0}
		model._apply_contact(event)
		mirror.append({"damage":event.damage,"impulse":event.impulse,"shield":d.shield,"broke":event.broke,"durability":model.fighters[side].durability,"chance":event.break_probability})
		check(event.shield_before>event.shield_after,"Shield durability loss missing from receipt")
		check(event.lance_durability_before>event.lance_durability_after,"Lance stress missing from receipt")
		check(event.break_probability>0.0,"A side cannot break its lance")
	check(mirror[0]==mirror[1],"Mirrored identical contact changed injury, wear or break RNG")
	# Explicit worn-gear contact checks both owners. This is a fixture, not
	# a claim that every natural match must break a healthy shield.
	for side in range(2):
		var model=Model.new("arena",stats,stats,12022)
		for f in model.fighters:f.speed=480;f.lance_stability=1;f.lean=0
		var defender=model.fighters[1-side]
		defender.shield=5.0
		model.fighters[side].durability=5.0
		var event={"type":"hit","attacker":side,"defender":1-side,"zone":"shield","speed":960.0,"position":Model.shield_position(defender),"shield_region":"center","eccentricity":0.0,"lever":0.0,"combat_elevation":0.0,"shaft_alignment":1.0}
		model._apply_contact(event)
		check(event.shield_broke and defender.shield<=0,"Worn shield is invulnerable on side "+str(1-side))
		check(event.broke and model.fighters[side].broken,"Worn lance is invulnerable on side "+str(side))
	var novice=Model.new("arena",stats,stats,12031)
	var novice_ai=load("res://scripts/core/opponent_ai.gd").new()
	novice_ai.configure(Free.PROFILES[0])
	var rng=RandomNumberGenerator.new();rng.seed=12031
	novice.phase="charge"
	var before=float(novice.fighters[1].aim)
	novice_ai.update(novice,1,0,1.0/120.0,rng)
	check(not novice.fighters[1].acted,"Entry opponent disabled its collision rather than visibly raising its lance")
	check(float(novice.fighters[1].aim)<before and absf(float(novice.fighters[1].aim)-before)<.04,"Entry opponent raises its lance through finite movement")
	var wrist_record=[]
	for side in range(2):
		var model=Model.new("arena",stats,stats,12023)
		model._ensure_body115(side)
		var f:Dictionary=model.fighters[side];var rider=model.bodies115[side]
		var target=Model.physical_targets115(f)
		var actual=rider.current_snapshot.pose.right
		actual.hand=Vector2(actual.elbow)+(Vector2(target.pose.right.hand)-Vector2(target.pose.right.elbow)).rotated(.30*int(f.direction))
		var max_wrist_rate=0.0;var max_shaft_rate=0.0
		for tick in range(240):
			var wrist=rider.wrist_compensation120;var shaft=rider.shaft_aim
			rider._advance_lance115(f,target,1.0/120.0)
			max_wrist_rate=maxf(max_wrist_rate,absf(rider.wrist_compensation120-wrist)*120)
			max_shaft_rate=maxf(max_shaft_rate,absf(rider.shaft_aim-shaft)*120)
		check(absf(rider.shaft_aim-float(target.aim))<.004,"Steady forearm error permanently offsets the held lance")
		check(max_wrist_rate<=1.60001 and max_shaft_rate<=6.00001,"Wrist or lance control teleported")
		var wrist=rider.wrist_compensation120
		rider.impact_age=0.0;actual.hand=Vector2(actual.elbow)+(Vector2(target.pose.right.hand)-Vector2(target.pose.right.elbow)).rotated(-.30*int(f.direction))
		rider._advance_lance115(f,target,1.0/120.0)
		check(is_equal_approx(wrist,rider.wrist_compensation120),"Fresh impact was immediately cancelled by wrist compensation")
		rider.body.conscious=false;rider.impact_age=1.0;rider._advance_lance115(f,target,1.0/120.0)
		check(is_equal_approx(wrist,rider.wrist_compensation120),"Unconscious rider actively corrected the wrist")
		wrist_record.append({"side":side,"wrist_rate":max_wrist_rate,"shaft_rate":max_shaft_rate})
	var lesson=Guide.new();lesson.step=6
	var fighter=Model.new("arena",stats,stats).fighters[0]
	lesson.observe(fighter,"charge",.01,{},[{"type":"hit","attacker":0,"zone":"head","damage":12.0,"impulse":9.0,"glanced":true}])
	check(lesson.step==6,"A glance incorrectly completed solid-hit training")
	lesson.observe(fighter,"charge",.01,{},[{"type":"hit","attacker":0,"zone":"body","damage":25.0,"impulse":40.0,"glanced":false}])
	check(lesson.step==7 and lesson.coach_attacks(),"Actual solid hit did not unlock blocking lesson")
	lesson.observe(fighter,"ended",.01,{},[{"type":"hit","attacker":1,"zone":"body"}])
	check(not lesson.complete(),"Body hit counted as a shield block")
	lesson.observe(fighter,"ended",.01,{},[{"type":"hit","attacker":1,"zone":"shield"}])
	check(not lesson.complete(),"An unbraced block skipped the support lesson")
	fighter.lean=.55
	lesson.observe(fighter,"ended",.01,{},[{"type":"hit","attacker":1,"zone":"shield"}])
	check(not lesson.complete() and lesson.block_pending,"A braced contact passed before its body response")
	lesson.finish_attempt(fighter)
	check(lesson.complete() and lesson.support_verified,"Resolved terminal shield block did not complete the lesson")
	check("不是擦过" in Feedback.explanation({"zone":"body","damage":10}),"Protected direct body hit labelled as glance")
	check("盾缘" in Feedback.explanation({"zone":"shield","glanced":true,"position_factor":.3,"angle_factor":1}),"Rim glance explanation ignores resolved geometry")
	check("盾面" in Feedback.explanation({"zone":"shield","glanced":true,"shield_region":"face","position_factor":.6,"angle_factor":.8}),"An offset shield-face strike is incorrectly called a rim strike")
	check("断枪" in Status.contact_text({"type":"hit","zone":"body","damage":20,"broke":true}),"Compact feedback erased a broken lance")
	check("你断枪" in Status.contact_text({"attacker":0,"zone":"shield","broke":true}),"Your lance break is labelled as the receiving opponent's weapon")
	check("对手断枪" in Status.contact_text({"attacker":1,"zone":"shield","broke":true}),"Enemy lance break lacks an owner in the hit notice")
	check("外缘" in Cues.line_text({"active":true,"zone":"head","incidence":.4}),"Edge-height preview looks like a central strike")
	var report_ui=load("res://scripts/ui/combat_report.gd")
	var falls=[{"type":"unseat","zone":"lance","defender":0,"ko":true,"unseated":true,"ko_reason":"impact","defender_hp_after":100},
		{"type":"unseat","zone":"shield","defender":1,"ko":true,"unseated":true,"ko_reason":"impact","defender_hp_after":92}]
	var causes=report_ui.review_cause120(falls,"arena")
	check("反冲" in causes and "盾" in causes and causes.count("血量尚多")==2,"Both healthy falls lost their separate recorded causes")
	check("反冲" in report_ui.next_action(falls),"A healthy recoil fall recommends repeating the same attack")
	var report={"passed":failures.is_empty(),"checks":checks,"failures":failures,"projection":{"max_adjacent_rotation_px":continuity,"render_endpoint_error":tip_error,"stub_collinearity_error":stub_error},"mirrored_contacts":mirror,"wrist_motor":wrist_record,"scope":"Protected headless contracts and explicit contact fixtures; not natural AI wins, rendering or human acceptance."}
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	quit(0 if failures.is_empty() else 1)
