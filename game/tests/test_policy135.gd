extends SceneTree
## Deliberately separate rendered poses from private command fields. Verify
## both real perception delay and a usable window to counter the chosen line.
const Brain=preload("res://scripts/core/opponent_ai.gd")
const Campaign=preload("res://scripts/core/campaign.gd")
const Model=preload("res://scripts/core/joust_match.gd")
const DT=1.0/120.0
var failures=[]
var rows=[]

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,why:String)->void:
	if not ok and not failures.has(why):failures.append(why)

func run()->void:
	var path=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--report="):path=a.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not state.save_path.contains("qa_"):
		quit(2)
		return
	for n in range(1,81):
		var cfg=Campaign.level(state.items,n).ai
		var transition=n>=15 and n<=20 and float(cfg.awareness)<.5
		check(cfg.has("guard_lesson135")==((n>=9 and n<=14) or transition),"scope "+str(n))
		if transition:check(int(cfg.guard_lesson135)==1 and cfg.attack_lesson=="show_line","expected chest opening "+str(n))
		if not cfg.has("guard_lesson135"):continue
		var high=observe(cfg,0,false)
		var private_change=observe(cfg,0,true)
		var low=observe(cfg,1,false)
		var flash=observe(cfg,2,false)
		check(high==private_change,"private commands changed decisions "+str(n))
		check(flash.guard==low.guard,"brief high feint got an instant response")
		check(high.guard==1.0,"held high never covered "+str(n))
		if n==10:
			check(observe(cfg,0,false,true).withdrawn and not high.withdrawn,"champion left unprotected")
		if n==11:
			check(low.guard!=high.guard and high.change>1.6,"no delayed read")
			check(high.moved and high.late_held,"defence skipped motion or tracked the last input")
			var exposed=observe(cfg,0,false,true)
			check(exposed.withdrawn and not high.withdrawn and not observe(cfg,2,false,true).withdrawn,"shield loss: voluntary evasion")
			check(exposed==observe(cfg,0,true,true),"private input triggered evasion")
		rows.append({"level":n,"high":high,"low":low,"flash":flash})
	var f=FileAccess.open(path,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows}))
	f.close()
	print("POLICY135 ",failures)
	quit(0 if failures.is_empty() else 1)

func observe(cfg:Dictionary,scenario:int,private_change:bool,broken:bool=false)->Dictionary:
	var b=Brain.new()
	b.configure(cfg)
	var m=Model.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=338
	var p=m.fighters[0]
	var ai=m.fighters[1]
	if broken:ai.shield=0.0
	p.x=-880.0;ai.x=880.0
	p.speed=320.0;ai.speed=320.0
	m.phase="charge"
	p._body_pose115={"hand":Vector2(0,-150),"head":Vector2(0,-225),"body":Vector2(0,-160),"flank":Vector2(0,-130),
		"shield_center":Vector2(0,-160),"lance_aim":0.0,"lance_projection_aim122":0.0}
	var change=-1.0
	var moved=false
	var old=-1.0
	var delay=Brain.curve(Brain.REACTION,cfg.awareness)+.35*float(cfg.get("training",0))
	var before_late=-1.0
	var trace=[]
	for t in range(560):
		if private_change:
			p.aim=.54 if t%2==0 else -.57
			p.guard_target=float(t%2)
			p.boost=not p.boost
		var high=(scenario==0 and t>=90 and t<440) or (scenario==2 and t>=100 and t<111)
		var desired=Model.head_position(ai).y if high else Model.flank_position(ai).y
		p._body_pose115.hand.y+=desired-Model.tip_position(p).y
		check(absf(Model.tip_position(p).y-desired)<.001,"invalid display fixture")
		if t==440:
			before_late=b.guard
			p.x=-191.0;ai.x=191.0
		var prior=float(ai.guard)
		var last_lean=float(ai.lean)
		b.update(m,1,1,DT,rng)
		if b.last_observation_time>=0:check(b.elapsed-b.last_observation_time>=delay-.00001,"reaction delay")
		if t>0 and old!=b.guard:
			check(change<0,"multiple corrections")
			change=b.elapsed
			moved=absf(float(ai.guard)-b.guard)>.05
			check(change>=.75+delay,"reaction before visible signal")
		if t%12==0:trace.append([b.zone,b.target_y,b.guard,ai.guard,ai.aim,ai.boost])
		check(absf(ai.lean-last_lean)<.04,"instant lean")
		check(absf(ai.guard-prior)<=maxf(.002,absf(ai.guard_rate)*DT+.0001),"instant shield motion")
		old=b.guard
	return {"guard":b.guard,"change":change,"moved":moved,"late_held":b.defense_committed and b.guard==before_late and change<440*DT,"trace":hash(trace),"withdrawn":ai.lean<-.55}
