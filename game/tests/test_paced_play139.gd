extends "test_play087.gd"
## Matched comparison for the fixed head, constant spur baseline in play087.
## This driver supplies controls in engine space. It does not represent OS
## input. Replays, time limits and match outcomes stay in the parent runner.
const Duel139=preload("res://scripts/core/joust_match.gd")
var target139: WeakRef
var pass139=-1
var since139=0.0
var next139=0.0
var reads139=[]
var turns139=0
var seed139=0

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	seed139=seed_value
	battle.autoplay=false
	root.get_node("GameState").profile.settings.mouse_only=true
	battle.wheel_lean=.15
	pass139=-1
	target139=weakref(battle)
	if not process_frame.is_connected(drive139):
		process_frame.connect(drive139)

func drive139()->void:
	var b=target139.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready or b.is_finished:return
	var m=b.match_model
	if m.phase!="charge":
		b.mouse_held=false
		return
	var self_rider:Dictionary=m.fighters[0]
	var other:Dictionary=m.fighters[1]
	if pass139!=m.pass_number:
		pass139=m.pass_number
		since139=m.time_elapsed
		next139=since139
		turns139+=1
	var gap=float(other.x)-float(self_rider.x)
	b.mouse_held=not self_rider.acted and gap>0 and (m.time_elapsed-since139<1.4 or gap<1580.0)
	if m.time_elapsed<next139 or self_rider.acted or gap<=0:return
	next139=m.time_elapsed+.23
	# Read the actual shield pose, never the next target or enemy inputs.
	var high=other.shield>0 and other.guard>.65
	var point=Duel139.body_position(other).lerp(Duel139.flank_position(other),.38) if high else Duel139.head_position(other)
	b._target_height132(point.y)
	reads139.append([seed139,pass139,snappedf(m.time_elapsed,.01),snappedf(gap,1.0),snappedf(other.guard,.01),high,b.mouse_held,snappedf(self_rider.stamina,.1)])

func run()->void:
	await super.run()
	if not is_instance_valid(root):return
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder.is_empty() or reads139.is_empty():return
	var path=folder+"/report.json"
	if not FileAccess.file_exists(path):return
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not report is Dictionary:return
	report.scope="Paced engine controller. Same replay seeds, posture, mid shield and opponent as play087. Early burst, rest, finish. Select lower chest or head from actual shield pose every 0.23 game seconds. No OS input or forced results."
	report.tactics139={"passes":turns139,"columns":["seed","pass","time","gap","guard","lower_line","spur","reserve"],"reads":reads139}
	var out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify(report,"\t"))
	out.close()
