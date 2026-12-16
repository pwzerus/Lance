extends "test_ladder136.gd"
## Only the shield policy changes between paired trials. Keep the actual
## reaction delay, observation history, posture and error of the same seed.
var guard137:="natural"
var pace137:=-1.0
var line137:=-1
var previous137:=0
var worst137:=0
var stalls137:=0
var at137:=0.0
var steps137:=0

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--guard="):guard137=arg.trim_prefix("--guard=")
		if arg.begins_with("--pace="):pace137=float(arg.trim_prefix("--pace="))
		if arg.begins_with("--line="):line137=int(arg.trim_prefix("--line="))
	if guard137 not in ["natural","middle","follow"] or pace137>1.0 or line137>2:
		quit(2)
		return
	await super.run()

func campaign_ai137(profile:Dictionary)->Dictionary:
	if pace137<0 and line137<0:return profile
	var variant=profile.duplicate(true)
	if pace137>=0:variant.pressure_ease=pace137
	if line137>=0:variant.lesson_offset=line137
	return variant

func follows_guard137(assisted:bool)->bool:
	return assisted if guard137=="natural" else guard137=="follow"

func play(n:int,option:int,campaign:bool)->Dictionary:
	previous137=0
	worst137=0
	stalls137=0
	at137=0.0
	steps137=0
	var row=super.play(n,option,campaign)
	row.guard_policy137=guard137
	row.pressure_override137=pace137
	row.line_override137=line137
	row.timing137={"max_us":worst137,"steps":steps137,"over_12ms":stalls137,"model_time":at137}
	return row

func record(m,pass_id:int,hits:Array)->void:
	var now=Time.get_ticks_usec()
	if previous137 and m.phase=="charge":
		steps137+=1
		var us=now-previous137
		if us>12000:stalls137+=1
		if us>worst137:
			worst137=us
			at137=m.time_elapsed
	previous137=now
	super.record(m,pass_id,hits)
