extends "test_balance134.gd"
## Compare delayed observation with a rehearsed, distance-triggered change.
## Both policies inherit the same perception lag, cadence and aim offsets.
var scenario136="read"

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):scenario136=arg.trim_prefix("--scenario=")
	if scenario136 not in ["read","repeat","after_first","head","flank","body","chest_open"]:
		quit(2)
		return
	await super.run()

func player_line132(_n:int)->String:
	return scenario136

func choose_line136(strategy:String,pass_id:int,seen:Array)->String:
	if strategy=="repeat" or (strategy=="after_first" and pass_id==1):
		# Delayed visible separation only, no live input or collision state.
		return "flank" if seen[5]<1950.0 else "head"
	if strategy=="chest_open":return "body" if seen[3]>.55 else "head"
	if strategy=="read" or strategy=="after_first":
		return super.choose_line136("opening",pass_id,seen)
	return super.choose_line136(strategy,pass_id,seen)
