extends "test_balance134.gd"
## The same input script runs against an archived and a current Windows PCK.
## Both use exactly the same observation delays, offsets, seeds and controls.
var requested_line135="head"

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--line="):requested_line135=arg.trim_prefix("--line=")
	if requested_line135 not in ["head","body","flank","opening","switch"]:
		quit(2)
		return
	await super.run()

func player_line132(_n:int)->String:
	return requested_line135
