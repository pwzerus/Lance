extends SceneTree
## Fixed clock ownership and serial/worker parity across slow motion, multiple
## physics callbacks, display-only callbacks and a second late dismount.
const FX=preload("res://scripts/visual/impact_fx.gd")
const DT=1.0/120.0

class Unit:
	extends RefCounted
	var steps=0
	func step(_h):steps+=1

class Fall:
	extends RefCounted
	const STEP_SECONDS=1.0/120.0
	var body=Unit.new()
	var shared115=true
	var settled=false
	var step_remainder=0.0
	var presented=0
	var completed=0
	var frame_calls=0
	func begin_frame117(dt):
		step_remainder+=dt
		return true
	func needs_step117():return step_remainder+1e-9>=STEP_SECONDS
	func prepare_step117():step_remainder=maxf(0,step_remainder-STEP_SECONDS)
	func complete_step117():completed+=1
	func finish_frame117():presented+=1
	func advance(dt):
		frame_calls+=1
		begin_frame117(dt)
		while needs_step117():
			prepare_step117()
			body.step(STEP_SECONDS)
			complete_step117()
		finish_frame117()

class Survivor:
	extends RefCounted
	var calls=0
	func advance_terminal_pose113(_dt):calls+=1

func _initialize():call_deferred("run")
func run():
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	var fx=FX.new()
	var a=Fall.new()
	var b=Fall.new()
	var survivor=Survivor.new()
	fx.bodies.append(a)
	var ticks=0
	var elapsed=0.0
	var errors=[]
	for frame in range(80):
		var rate=[.15,.4,1.,1.][frame%4]
		for k in range(1+frame%4):
			fx.advance_terminal135(survivor,DT*rate)
			ticks+=1
			elapsed+=DT*rate
		fx._present_falls135(2.0*DT)
		fx._present_falls135(.5*DT)
		if a.body.steps!=floori(elapsed/DT+1e-7) or a.completed!=a.body.steps or a.presented!=frame+1 or survivor.calls!=ticks:
			errors.append("dropped or duplicated time "+str(frame))
	fx.advance_terminal135(survivor,DT)
	fx.bodies.append(b)
	fx.advance_terminal135(survivor,DT)
	fx._present_falls135(2*DT)
	if a.frame_calls!=0 or b.frame_calls!=1 or a.presented!=81 or a.completed!=floori(elapsed/DT+1e-7)+2:errors.append("late second handoff")
	if fx.terminal_jobs135<1 or fx.terminal_jobs135!=fx.terminal_joins135 or fx.terminal_jobs135!=a.completed:errors.append("worker balance")
	var output={"passed":errors.is_empty(),"failures":errors,"ticks":survivor.calls,"solves":a.body.steps,"paired":fx.terminal_jobs135,"joined":fx.terminal_joins135}
	fx.free()
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(output))
	print("CLOCK135 ",output)
	quit(0 if errors.is_empty() else 1)
