extends SceneTree
## Sustained gallop with no opponent, unchanging controls and no impact.
## Exercise both leads and both lanes across the saddle's range of motion.
const Model=preload("res://scripts/core/joust_match.gd")
const Campaign=preload("res://scripts/core/campaign.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120.0
var rows=[]
var failures=[]
var path=""
var state
var ticks=480

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var first=0
	var count=60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--folder="):path=a.trim_prefix("--folder=")
		if a.begins_with("--first="):first=int(a.trim_prefix("--first="))
		if a.begins_with("--count="):count=clampi(int(a.trim_prefix("--count=")),1,120)
		if a.begins_with("--ticks="):ticks=clampi(int(a.trim_prefix("--ticks=")),120,1200)
	state=root.get_node("GameState")
	if path.is_empty() or DirAccess.dir_exists_absolute(path) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(path)
	for n in range(first,first+count):
		run_one(n)
		if rows.size()%4==0:
			write(false)
			await process_frame
	write(true)
	quit(0 if failures.is_empty() else 1)

func write(done:bool)->void:
	var file=FileAccess.open(path+("/report.json" if done else "/partial.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty(),"failures":failures,"ticks":ticks,"rows":rows}))
	file.close()

func run_one(n:int)->void:
	var stats=Catalogue.stats(state.items,Campaign.level(state.items,[1,37,74][(n/20)%3]).equipment)
	var model=Model.new("arena",stats,stats,132000+n)
	var f=model.fighters[0]
	var facing=1 if n%2==0 else -1
	f.x=-1000.0*facing
	f.lane_y=32.0*facing
	f.direction=facing
	f.speed=462.0 if (n/10)%2==0 else 500.0
	f.gait_moving=true
	f.gait_phase=fmod(floor(n/2.0)*1.23,TAU)
	f.lean=[1.0,.88,.55,0.0,-1.0][(n/2)%5]
	f.guard=[1.0,.43,0.0][(n/2)%3]
	f.aim=[.12,-.18,.35][(n/4)%3]
	model._ensure_body115(0)
	var rider=model.bodies115[0]
	var peak=Vector2.ZERO
	var max_loss=0.0
	var exit_tick=-1
	for t in range(ticks):
		f.x+=f.speed*facing*DT
		f.gait_phase+=TAU*Model.Gait.frequency(f.speed)*DT
		model._advance_body115(0,DT)
		var d=rider.body.pelvis_x-rider.last_support.saddle+Vector2(0,10)
		peak.x=maxf(peak.x,absf(d.x))
		peak.y=maxf(peak.y,absf(d.y))
		max_loss=maxf(max_loss,rider.unsupported_time)
		if rider.detached:
			exit_tick=t
			failures.append("no-hit exit "+str(n))
			break
	rows.append({"id":n,"lean":f.lean,"speed":f.speed,"facing":facing,"guard":f.guard,"aim":f.aim,
		"exit_tick":exit_tick,"max_offset":peak.x,"max_height":peak.y,"loss":max_loss})
