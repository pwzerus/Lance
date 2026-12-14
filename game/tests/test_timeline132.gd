extends "test_play087.gd"

# Only enable the opt-in engine timing counters when requested. No image or
# log writes on measured frames. Keep the largest 32 gaps with their context.
const Trace=preload("res://scripts/core/frame_trace099.gd")
var worst=[]
var groups={}
var watch:WeakRef
var prev_us:=0
var folder132:=""
var seed132:=0
var previous_phase:=""

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	watch=weakref(battle)
	seed132=seed_value
	if not process_frame.is_connected(tally):process_frame.connect(tally)

func tally()->void:
	var b=watch.get_ref()
	if not is_instance_valid(b):return
	var now=Time.get_ticks_usec()
	var ms=(now-prev_us)*.001 if prev_us else 0.0
	prev_us=now
	var phase="loading" if not b.presentation_ready else str(b.match_model.phase)
	if b.presentation_ready:
		if b.is_finished:phase="result"
		elif b.match_model.fighters.any(func(f):return f.get("unseated",false)):phase="fall"
		elif b.exchange_state.get("impact_active",false):phase="impact"
	var costs=Trace.take_interval()
	var calls=Trace.take_call_counts115()
	if not groups.has(phase):groups[phase]={"frames":0,"total_ms":0.0,"over_33":0,"over_50":0,"cost":{}}
	var bucket=groups[phase]
	bucket.frames+=1
	bucket.total_ms+=ms
	if ms>33.334:bucket.over_33+=1
	if ms>50.0:bucket.over_50+=1
	for key in costs:bucket.cost[key]=bucket.cost.get(key,0.0)+costs[key]
	if ms>25.0 and (worst.size()<32 or ms>worst.back().ms):
		worst.append({"ms":ms,"seed":seed132,"frame":Engine.get_process_frames(),"from":previous_phase,
			"to":phase,"calls":calls,"cost":costs,"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
		worst.sort_custom(func(a,b2):return a.ms>b2.ms)
		if worst.size()>32:worst.pop_back()
	previous_phase=phase

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--folder="):folder132=a.trim_prefix("--folder=")
	if folder132.is_empty() or DirAccess.dir_exists_absolute(folder132) or not Trace.enabled or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	await super.run()
	if process_frame.is_connected(tally):process_frame.disconnect(tally)
	if not FileAccess.file_exists(folder132+"/report.json"):return
	for bucket in groups.values():
		for key in bucket.cost:
			bucket.cost[key]=snappedf(float(bucket.cost[key])/bucket.frames,.001)
		bucket.fps=snappedf(bucket.frames*1000.0/maxf(.001,bucket.total_ms),.01)
	var file=FileAccess.open(folder132+"/timeline.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"worst":worst,"phases":groups,"marks":Trace.rows}))
	file.close()
