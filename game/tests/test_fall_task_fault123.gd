extends SceneTree
## Scheduler-boundary probes, not body-physics or rendering acceptance. The
## current ImpactFX source is copied in memory with only native task/error API
## boundaries replaced. Every simulated wait error follows a real successful join.
const Effects123=preload("res://scripts/visual/impact_fx.gd")
const Trace123=preload("res://scripts/core/frame_trace099.gd")
const SOURCE123="res://scripts/visual/impact_fx.gd"
const CASES123=["normal","start_rejected","wait_invalid","wait_busy"]

class Body123:
	extends RefCounted
	var steps123=0
	var elapsed123=0.0
	var threads123:Array=[]
	func step(delta:float)->void:
		steps123+=1;elapsed123+=delta
		threads123.append(OS.get_thread_caller_id())
	func snapshot123()->Array:
		return [steps123,elapsed123,threads123.duplicate()]

class Actor123:
	extends RefCounted
	const STEP_SECONDS=1.0/120.0
	var body=Body123.new()
	var visual=RefCounted.new()
	var settled=false
	var remainder123=0.0
	var begins123=0
	var prepares123=0
	var completes123=0
	var finishes123=0
	var sequence123:Array=[]
	func begin_frame117(delta:float)->bool:
		begins123+=1;sequence123.append("begin")
		remainder123+=clampf(delta,0.0,.25)
		return true
	func needs_step117()->bool:return remainder123+0.000000001>=STEP_SECONDS
	func prepare_step117()->void:
		prepares123+=1;sequence123.append("prepare")
		remainder123=maxf(0.0,remainder123-STEP_SECONDS)
	func complete_step117()->void:
		completes123+=1;sequence123.append("complete")
	func finish_frame117()->void:
		finishes123+=1;sequence123.append("finish")
	func advance(delta:float)->void:
		begin_frame117(delta)
		while needs_step117():
			prepare_step117();body.step(STEP_SECONDS);complete_step117()
		finish_frame117()
	func snapshot123()->Array:
		return [settled,remainder123,begins123,prepares123,completes123,finishes123,sequence123.duplicate(),body.snapshot123()]

class Hooks123:
	extends RefCounted
	static var fault123="normal"
	static var starts123=0
	static var waits123=0
	static var exits123=0
	static var task_ids123:Array=[]
	static var real_waits123:Array=[]
	static var messages123:Array=[]
	static var actor_refs123:Array=[]
	static var stop_state123=PackedByteArray()
	static var native_join_failed123=false
	static func reset123(fault:String,actors:Array)->void:
		fault123=fault;starts123=0;waits123=0;exits123=0
		task_ids123.clear();real_waits123.clear();messages123.clear();actor_refs123.clear()
		stop_state123=PackedByteArray();native_join_failed123=false
		for actor in actors:actor_refs123.append(weakref(actor))
	static func start123(body,delta:float)->int:
		starts123+=1
		if fault123=="start_rejected":return -1
		var task_id=WorkerThreadPool.add_task(body.step.bind(delta))
		task_ids123.append(task_id)
		return task_id
	static func wait123(task_id:int)->int:
		waits123+=1
		var status=WorkerThreadPool.wait_for_task_completion(task_id)
		real_waits123.append(status)
		if status!=OK:
			native_join_failed123=true
			return status
		if fault123=="wait_invalid":return ERR_INVALID_PARAMETER
		if fault123=="wait_busy":return ERR_BUSY
		return OK
	static func snapshot123()->Array:
		var result:Array=[]
		for reference in actor_refs123:
			var actor=reference.get_ref()
			result.append(actor.snapshot123() if actor!=null else ["released"])
		return result
	static func record123(message:String)->void:
		messages123.append(message)
		if not native_join_failed123:stop_state123=var_to_bytes(snapshot123())
	static func exit123()->void:
		exits123+=1
		# Simulated errors never kill. A genuinely failed native join keeps the
		# original current-process boundary; no possibly live body is inspected.
		if native_join_failed123:OS.kill(OS.get_process_id())

var report123=""
var failures123:Array=[]
var checks123=0
var rows123:Array=[]
var sources123:Dictionary={}
var weak_objects123:Array=[]
var changes123:Array=[]
var code123=""
var raw_source_sha123=""
var reverse_equal123=false
var source_failed123=false
var unsafe_keepalive123:Array=[]

func _initialize()->void:call_deferred("run")
func check123(ok:bool,message:String)->void:
	checks123+=1
	if not ok and message not in failures123:failures123.append(message)

func source123(path:String)->void:
	if sources123.size()>=512 or not FileAccess.file_exists(path):
		source_failed123=true;check123(false,"Missing or excessive source inventory: "+path);return
	var digest=FileAccess.get_sha256(path).to_lower()
	if digest.length()!=64:source_failed123=true;check123(false,"Cannot fingerprint "+path);return
	sources123[path]=digest

func tree123(path:String,depth:int)->void:
	if depth>8:source_failed123=true;check123(false,"Source depth exceeded");return
	var directory=DirAccess.open(path)
	if directory==null:source_failed123=true;check123(false,"Missing directory "+path);return
	var children=directory.get_directories();children.sort()
	for child in children:
		if not child.begins_with("."):tree123(path.path_join(child),depth+1)
	var files=directory.get_files();files.sort()
	for file in files:
		if file.get_extension() in ["gd","json"]:source123(path.path_join(file))

func prepare_source123()->bool:
	var original=FileAccess.get_file_as_string(SOURCE123)
	var ending="\r\n" if original.contains("\r\n") else "\n"
	changes123=[
		["class_name ImpactFX"+ending,"# Dynamic QA copy; no global class registration."+ending],
		["static var body_task_failed123 = false"+ending,"static var body_task_failed123 = false"+ending+"static var fault_hook123"+ending],
		["WorkerThreadPool.add_task(ready[0].body.step.bind(ready[0].STEP_SECONDS))","fault_hook123.start123(ready[0].body,ready[0].STEP_SECONDS)"],
		["WorkerThreadPool.wait_for_task_completion(job)","fault_hook123.wait123(job)"],
		["push_error(message)","fault_hook123.record123(message)"],
		["OS.kill(OS.get_process_id())","fault_hook123.exit123()"],
	]
	code123=original
	for change in changes123:
		if code123.count(str(change[0]))!=1:return false
		code123=code123.replace(str(change[0]),str(change[1]))
	var restored=code123
	for index in range(changes123.size()-1,-1,-1):
		var change=changes123[index]
		if restored.count(str(change[1]))!=1:return false
		restored=restored.replace(str(change[1]),str(change[0]))
	var file=FileAccess.open(SOURCE123,FileAccess.READ)
	var original_bytes=file.get_buffer(file.get_length());file.close()
	reverse_equal123=restored.to_utf8_buffer()==original_bytes
	raw_source_sha123=FileAccess.get_sha256(SOURCE123)
	return reverse_equal123

func run()->void:
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--report=") and report123.is_empty():report123=arg.trim_prefix("--report=")
		elif arg!="--test-profile":push_error("Fall task fault accepts report and test-profile only");quit(2);return
	var state=root.get_node_or_null("GameState")
	if report123.is_empty() or FileAccess.file_exists(report123) or FileAccess.file_exists(report123+".partial") or state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in args or Trace123.enabled:
		push_error("Requires protected isolated QA, a new report and Trace disabled");quit(2);return
	for path in ["res://project.godot","res://tests/test_fall_task_fault123.gd"]:source123(path)
	for path in ["res://scripts","res://data"]:tree123(path,0)
	if source_failed123:finish123("source_error");return
	if not prepare_source123():check123(false,"Current production API boundary not integrated or source cannot be reversed exactly");finish123("not_integrated");return
	check123(not Effects123.body_task_failed123,"Production scheduler was not already failed before QA")
	for fault in CASES123:
		run_case123(str(fault))
		if not unsafe_keepalive123.is_empty():return
		check_released123()
	check123(rows123.size()==4,"All four bounded fixtures completed")
	check123(not Effects123.body_task_failed123,"Synthetic failures did not lock the production Script")
	finish123("complete")

func run_case123(fault:String)->void:
	# Each fixture has an independent static lock; no failed production state
	# is reset or reused. The generated copy never enters the scene tree.
	var candidate=GDScript.new();candidate.source_code=code123
	if candidate.reload()!=OK or not candidate.can_instantiate():check123(false,"Cannot compile exact diagnostic copy");return
	var scheduler=candidate.new()
	scheduler.set("fault_hook123",Hooks123)
	check123(scheduler.get("fault_hook123")==Hooks123,"Actual dynamic hook assignment")
	var actors:Array=[Actor123.new(),Actor123.new()]
	for actor in actors:
		for object in [actor,actor.body,actor.visual]:weak_objects123.append(weakref(object))
	Hooks123.reset123(fault,actors)
	var delta=2.0*Actor123.STEP_SECONDS
	scheduler.advance_falls117(actors,delta,true)
	if Hooks123.native_join_failed123:
		# The original self-termination normally cannot return. If it does,
		# retain at most this one fixture without inspecting/freeing its body;
		# the required external protection timeout terminates the QA child.
		unsafe_keepalive123=[candidate,scheduler,actors]
		write123({"schema":"fall-task-fault123-v1","status":"unsafe_native_join","complete":false,"passed":false,"source_hashes":sources123,"real_wait_results":Hooks123.real_waits123.duplicate(),"scope":"Real join failed; no further body read, disposal, fixture or pass claim. Current-process termination invoked; external guardian remains active."})
		return
	var failed=fault!="normal"
	var tasks=2 if fault=="normal" else (0 if fault=="start_rejected" else 1)
	check123(Hooks123.starts123==(2 if fault=="normal" else 1),fault+": actual dispatch API calls")
	check123(Hooks123.waits123==tasks and Hooks123.task_ids123.size()==tasks,fault+": one real wait per actual task")
	check123(Hooks123.real_waits123==([OK,OK] if tasks==2 else [OK] if tasks==1 else []),fault+": successful real joins before any simulated error")
	for id in Hooks123.task_ids123:check123(int(id)>=0,fault+": valid actual task ID")
	check123(bool(scheduler.get("body_task_failed123"))==failed,fault+": original static failure latch")
	check123(Hooks123.messages123.size()==(1 if failed else 0) and Hooks123.exits123==(1 if failed else 0),fault+": original stop/log/exit ordering reached once")
	var states=Hooks123.snapshot123();var after=var_to_bytes(states)
	var stop_exact=true;var frozen=true
	for side in range(2):
		var actor=actors[side]
		check123(actor.begins123==1 and actor.prepares123==(2 if not failed else 1),fault+": original begin/prepare protocol")
		check123(actor.body.steps123==tasks,fault+": independent body step count")
		check123(actor.completes123==(2 if not failed else 0) and actor.finishes123==(1 if not failed else 0),fault+": publish/finish excluded after failure")
		if not failed:check123(actor.sequence123==["begin","prepare","complete","prepare","complete","finish"],"normal: original complete/finish ordering")
	if failed:
		stop_exact=after==Hooks123.stop_state123
		check123(stop_exact,fault+": no body or actor mutation after stop boundary")
		var calls=[Hooks123.starts123,Hooks123.waits123,Hooks123.exits123,Hooks123.messages123.size()]
		# The latch precedes even the single-rider/serial/empty fallback paths.
		for input in [[actors,delta,true],[actors,delta,false],[[actors[0]],delta,true],[[],delta,true]]:
			scheduler.advance_falls117(input[0],input[1],input[2])
			var unchanged=var_to_bytes(Hooks123.snapshot123())==after
			frozen=frozen and unchanged
			check123(unchanged,fault+": subsequent invocation leaves all fake actor/body fields exact")
			check123(calls==[Hooks123.starts123,Hooks123.waits123,Hooks123.exits123,Hooks123.messages123.size()],fault+": failed scheduler does not reenter task or stop APIs")
	rows123.append({"case":fault,"tasks":tasks,"real_wait_results":Hooks123.real_waits123.duplicate(),"task_ids":Hooks123.task_ids123.duplicate(),"states":states,"messages":Hooks123.messages123.duplicate(),"exit_boundary_calls":Hooks123.exits123,"static_failure_lock":scheduler.get("body_task_failed123"),"stop_to_return_exact":stop_exact,"subsequent_calls_exact":frozen})
	Hooks123.actor_refs123.clear();actors.clear();scheduler.free();candidate=null

func check_released123()->void:
	var alive=0
	for reference in weak_objects123:
		if reference.get_ref()!=null:alive+=1
	check123(alive==0,"Completed diagnostic actors, independent bodies and visuals are released")

func write123(report:Dictionary)->bool:
	var file=FileAccess.open(report123,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(report,"\t"));var error=file.get_error();file.close();return error==OK

func finish123(status:String)->void:
	check_released123()
	for path in sources123:check123(FileAccess.get_sha256(path).to_lower()==str(sources123[path]),"Source changed during diagnostic: "+path)
	var complete=status=="complete" and rows123.size()==4
	var passed=complete and failures123.is_empty() and reverse_equal123
	var report={"schema":"fall-task-fault123-v1","status":status,"complete":complete,"passed":passed,"checks":checks123,"failures":failures123,"rows":rows123,"source_hashes":sources123,"production_source_sha256":raw_source_sha123,"generated_source_sha256":code123.sha256_text(),"reverse_raw_bytes_equal":reverse_equal123,"source_changes":changes123,"tracked_weak_objects":weak_objects123.size(),"scope":"Current complete ImpactFX source compiled in memory. Only global class registration, hook binding and add/wait/log/exit API boundaries change; original loops, conditions, static failure latch and callback ordering stay exact. Four finite fake-Actor protocol fixtures use actual independent RefCounted body worker tasks. Simulated wait errors follow successful real joins; failed callbacks never publish/finish and later parallel/serial/single/empty invocations remain frozen. No normal engine/body algorithm is modified.","not_covered":["actual full-body physical trajectories or GPU quality","genuinely lost/blocked native worker and production OS.kill execution","performance or human feel"]}
	if not write123(report):quit(2);return
	Hooks123.actor_refs123.clear();weak_objects123.clear()
	quit(0 if passed else (2 if status in ["not_integrated","source_error"] else 1))
