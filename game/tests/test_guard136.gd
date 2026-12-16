extends "test_policy135.gd"
## Private control changes, a one-frame feint and a genuine late switch
## must have distinguishable effects. Memory never overrides a live block.
func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not state.save_path.contains("qa_") or not "--test-profile" in OS.get_cmdline_user_args():
		quit(2)
		return
	for level in range(1,81):
		var cfg=Campaign.level(state.items,level).ai
		var enabled=bool(cfg.get("guard_memory136",false))
		var transition=level>=15 and level<=20 and float(cfg.awareness)<.5
		check(enabled==((level>=11 and level<=14) or transition),"memory scope "+str(level))
		if level==15:check(enabled and int(cfg.guard_lesson135)==1,"lost defence on entering war")
		if not enabled:continue
		var high=observe_two(cfg,0,false)
		var flash=observe_two(cfg,1,false)
		var switched=observe_two(cfg,2,false)
		var secret=observe_two(cfg,2,true)
		check(high.finish==1.0 and high.next==1.0,"high line should stay high")
		check(flash.next==high.next,"one-frame feint changed next pass")
		check(switched.finish==high.finish and switched.next==0.0,"only the next pass should adapt")
		check(switched==secret,"defender responded to invisible controls")
		check(switched.travel>.3,"shield skipped its travel")
		rows.append({"level":level,"held":high,"switched":switched,"flash":flash})
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"rows":rows,"passed":failures.is_empty(),"failures":failures}))
	file.close()
	print("GUARD136 ",failures)
	quit(0 if failures.is_empty() else 1)

func observe_two(cfg:Dictionary,kind:int,hidden:bool)->Dictionary:
	var brain=Brain.new()
	brain.configure(cfg)
	var m=Model.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=914
	var p=m.fighters[0]
	var ai=m.fighters[1]
	m.phase="charge"
	p.speed=320.0
	ai.speed=320.0
	p._body_pose115={"hand":Vector2(0,-150),"head":Vector2(0,-225),"body":Vector2(0,-160),"flank":Vector2(0,-130),
		"shield_center":Vector2(0,-160),"lance_aim":0.0,"lance_projection_aim122":0.0}
	var ticks=[]
	for t in range(750):
		# Time to contact goes from 2.7 s to 0.85 s, leaving enough
		# observation time after commitment to sample a visible change.
		var remaining=lerpf(2.70,.85,clampf((t-310.0)/440.0,0.0,1.0))
		ai.x=(remaining*640.0+Model.lance_length(ai)+40.0)*.5
		p.x=-ai.x
		var low=(kind==1 and t==430) or (kind==2 and t>=390)
		var target=Model.flank_position(ai) if low else Model.head_position(ai)
		p._body_pose115.hand.y+=target.y-Model.tip_position(p).y
		if hidden:
			p.aim=-.54 if t%2==0 else .51
			p.guard_target=float(t%2)
			p.boost=not p.boost
		brain.update(m,1,1,DT,rng)
		if t==380:check(brain.read_locked135,"high read did not lock")
		if t>390:check(brain.guard==1.0,"late switch redirected a committed shield")
		if t%10==0:ticks.append([ai.guard,brain.guard,brain.zone,brain.target_y,ai.aim])
	var finish=brain.guard
	var old=float(ai.guard)
	m.pass_number+=1
	m.phase="ready"
	brain.update(m,1,1,DT,rng)
	check(absf(ai.guard-old)<=maxf(.002,absf(ai.guard_rate)*DT+.0001),"instant movement on reset")
	return {"finish":finish,"next":brain.guard,"travel":absf(brain.guard-ai.guard),"visible":hash(ticks)}
