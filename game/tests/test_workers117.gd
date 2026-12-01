extends "test_fall_v057.gd"
## Feasibility probe only. Each worker exclusively owns one independent body;
## no active Node, render operation or shared mutable container is accessed.
const Clone117=preload("res://tests/test_solver_pair115.gd")
const Body117=preload("res://scripts/visual/rider_body114.gd")
class Batch117:
	extends RefCounted
	var body:RefCounted
	var count:int
	func run() -> void:
		for i in range(count):body.step(1.0/120.0)

func run() -> void:
	var bit_exact="--bit-exact" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	var rows=[]
	for zone in ["head","body","shield"]:
		for batch_size in [1,2,4]:
			var stage=Node2D.new();root.add_child(stage)
			var pairs=[];var workers=[]
			for facing in [-1,1]:
				var actor=make_actor(stage,zone,facing,false,false)
				actor.set_process(false)
				var a=Clone117.clone_body115(actor.body,Body117)
				var b=Clone117.clone_body115(actor.body,Body117)
				a.collect_ground_feedback117=true;b.collect_ground_feedback117=true
				pairs.append([a,b])
				var worker=Batch117.new();worker.body=b;worker.count=batch_size;workers.append(worker)
			var timing=[0,0];var error=0.0;var vector_exact=true
			for tick in range(720/batch_size):
				for candidate in ([false,true] if tick%2==0 else [true,false]):
					var at=Time.get_ticks_usec()
					if candidate:
						var job=WorkerThreadPool.add_task(workers[0].run)
						workers[1].run()
						var waited=WorkerThreadPool.wait_for_task_completion(job)
						check(waited==OK,"Worker completion and cleanup",{"error":waited})
					else:
						for pair in pairs:
							for i in range(batch_size):pair[0].step(1.0/120.0)
					timing[int(candidate)]+=Time.get_ticks_usec()-at
				for pair in pairs:
					error=maxf(error,compare117(pair[0],pair[1]))
					vector_exact=vector_exact and vectors_equal117(pair[0],pair[1])
			check(vector_exact and error<=(0.0 if bit_exact else .000000000001),"Worker vector state and scalar precision",{"zone":zone,"batch":batch_size,"error":error,"vectors_exact":vector_exact})
			rows.append({"zone":zone,"steps_per_job":batch_size,"sequential_us":timing[0],"worker_us":timing[1],"state_error":error,"vectors_exact":vector_exact})
			stage.free()
	FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"bit_exact_required":bit_exact,"scalar_epsilon":0.0 if bit_exact else .000000000001,"scope":"Isolated pure-body scheduling feasibility only. Same 120Hz and substeps, alternating same-process measurements. Exact float32 vectors, separate double precision bound (356 strict comparison retained as failure). Not integrated gameplay FPS or thread lifecycle acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)

func compare117(a,b) -> float:
	var error=maxf(a.x.distance_to(b.x),a.pelvis_x.distance_to(b.pelvis_x))
	error=maxf(error,maxf(a.v.distance_to(b.v),a.pelvis_v.distance_to(b.pelvis_v)))
	for key in ["theta","omega","pelvis_theta","pelvis_omega","shield_theta115","shield_omega115","shield_roll"]:error=maxf(error,absf(float(a.get(key))-float(b.get(key))))
	for i in range(Body117.COUNT):error=maxf(error,maxf(a.p[i].distance_to(b.p[i]),a.vel[i].distance_to(b.vel[i])))
	for key in a.feet115:
		for field in ["angle","omega"]:error=maxf(error,absf(float(a.feet115[key][field])-float(b.feet115[key][field])))
	return error

static func vectors_equal117(a,b) -> bool:
	return a.p==b.p and a.vel==b.vel and a.x==b.x and a.v==b.v and a.pelvis_x==b.pelvis_x and a.pelvis_v==b.pelvis_v
