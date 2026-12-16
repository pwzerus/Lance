extends "test_play087.gd"
## Run the same actual combat as PLAY087. Split the measured cost of terminal
## frames by first ground contact, simultaneous falls and slow motion.
var watched136:WeakRef
var stages136:Dictionary={}
var ticks136:Dictionary={}
var previous136=0
var last_tick136=0
var timed_steps136=0
var max_outstanding136=0
var seen136={}
var ahead136={}
var both136={}
var requested136=-1

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,requested136 if requested136>=0 else seed_value)
	watched136=weakref(battle)
	previous136=0
	last_tick136=Engine.get_physics_frames()
	if not process_frame.is_connected(sample136):process_frame.connect(sample136)

func sample136()->void:
	var now=Time.get_ticks_usec()
	var elapsed=(now-previous136)*.001
	var ticks=Engine.get_physics_frames()-last_tick136
	var first=previous136==0
	previous136=now
	last_tick136+=ticks
	if first:return
	var b=watched136.get_ref()
	if not is_instance_valid(b) or not is_instance_valid(b.effects) or b.get_parent().result_visible:return
	var fx=b.effects
	var count=fx.bodies.size()
	if count==0:return
	if "ahead_steps136" in fx:
		check(fx.ahead_failures136==0,"Ahead solve fell back")
		check(fx.ahead_peak136<=8,"Exceeded lookahead bound")
		var fx_id=fx.get_instance_id()
		ahead136[fx_id]=[fx.ahead_steps136,fx.ahead_joins136,fx.ahead_us136,fx.ahead_peak136]
		if "pair_consumed136" in fx:
			both136[fx_id]=fx.pair_consumed136
			check(fx.pair_streams136.size()<=2,"Too many rider streams")
	var touches=0
	var awake=0
	for body in fx.bodies:
		if not is_instance_valid(body):continue
		if body.grounded:touches+=1
		if not body.settled:awake+=1
		check(is_finite(body.age) and body.position.is_finite(),"Nonfinite fall")
		var key=body.get_instance_id()
		var old=float(seen136.get(key,0.0))
		check(body.age>=old,"Body ran backwards")
		timed_steps136+=roundi((body.age-old)*120.0)
		seen136[key]=body.age
	var name=("double_" if count>1 else "single_")+("rest" if awake==0 else "ground" if touches else "air")
	if Engine.time_scale<.99:name+="_slow"
	if not stages136.has(name):
		stages136[name]=[]
		ticks136[name]=0
	stages136[name].append(elapsed)
	ticks136[name]+=ticks
	max_outstanding136=maxi(max_outstanding136,fx.terminal_jobs135-fx.terminal_joins135)
	check(fx.terminal_jobs135==fx.terminal_joins135,"Unjoined terminal physics job")

func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--repeat-seed="):requested136=int(arg.trim_prefix("--repeat-seed="))
		if arg.begins_with("--folder="):path=arg.trim_prefix("--folder=")+"/report.json"
	await super.run()
	if not FileAccess.file_exists(path):return
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	var parts={}
	for key in stages136:
		parts[key]=stats(stages136[key])
		parts[key].fixed_callbacks=ticks136[key]
	if requested136>=0:
		for row in report.matches:row.seed=requested136
	report.falls136={"ahead":ahead136,"pair_steps":both136,"bodies":seen136.size(),"ticks":timed_steps136,"max_jobs_after_callback":max_outstanding136,"intervals":parts}
	report.scope="Main/Battle autoplay with normal rewards and replay. Timing intervals classified by the state at frame end. No forced fall."
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify(report))
	file.close()
