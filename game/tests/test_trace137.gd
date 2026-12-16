extends "test_perf136.gd"
## Independent timing of shipped builds. Never enable the legacy trace switch:
## that switch intentionally routes mounted bodies through the serial solver.
var last137:=0
var tick137:=0
var ticks137:=0
var pre137:=0
var post137:=0
var previous137=""
var slow137=[]
var ring137=[]
var follow137:=0
var start137:=0
var sums137={}
var sample_id137:=0
var deferred137:=0
var repaid137:=0

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	if start137>0:return
	start137=Time.get_ticks_usec()
	physics_frame.connect(tick_start137)
	process_frame.connect(frame137)
	RenderingServer.frame_pre_draw.connect(before137)
	RenderingServer.frame_post_draw.connect(after137)

func tick_start137()->void:
	if tick137==0:tick137=Time.get_ticks_usec()
	ticks137+=1

func before137()->void:
	pre137=Time.get_ticks_usec()

func after137()->void:
	post137=Time.get_ticks_usec()

func frame137()->void:
	var now:=Time.get_ticks_usec()
	var b=watched136.get_ref()
	var phase="other"
	if is_instance_valid(b):
		if "delayed137" in b:
			deferred137=maxi(deferred137,b.delayed137)
			repaid137=maxi(repaid137,b.repaid137)
		phase="result" if b.get_parent().result_visible else str(b.match_model.phase)
		if phase!="result" and b.exchange_state.get("impact_active",false):phase="contact"
	if last137>0 and pre137>=last137 and post137>=pre137:
		var first_tick:=tick137 if tick137>0 else now
		var row=[sample_id137,previous137,phase,now-last137,pre137-last137,post137-pre137,first_tick-post137,now-first_tick,ticks137,now-start137]
		if not sums137.has(phase):sums137[phase]=[0,0,0,0,0,0,0]
		var s=sums137[phase]
		s[0]+=1
		for i in range(1,7):s[i]+=row[i+2]
		if row[3]>30000:follow137=3
		if follow137>0 and slow137.size()<2400:
			for sample in ring137:
				if slow137.is_empty() or slow137.back()[0]<sample[0]:slow137.append(sample)
			slow137.append(row)
			follow137-=1
		ring137.append(row)
		if ring137.size()>2:ring137.pop_front()
	sample_id137+=1
	last137=now
	pre137=0
	post137=0
	tick137=0
	ticks137=0
	previous137=phase

func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):path=arg.trim_prefix("--folder=")+"/trace137.json"
	await super.run()
	if not start137 or path.is_empty():return
	var out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify({"columns":["frame","previous","phase","us","process_to_predraw","draw","postdraw_to_tick","physics_to_process","ticks","elapsed_us"],"peak_cumulative_deferred":deferred137,"peak_cumulative_repaid":repaid137,"count":sample_id137,"totals":sums137,"windows":slow137}))
	out.close()
