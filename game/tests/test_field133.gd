extends SceneTree
## Both actors start from rest. Keep the defence fixed and track a body
## landmark every 100ms using normal controls. No synthetic collisions.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120
var failures=[]
var rows=[]
var path=""
var gs
func _initialize():
	call_deferred("run")

func play(side,guard,zone,heavy,boost):
	var kit=gs.default_profile().equipped
	if heavy:kit.merge({"armor":"eng_armor_5","shield":"eng_shield_5"},true)
	var stats=Catalogue.stats(gs.items,kit)
	var m=Model.new("arena",stats,stats,133)
	var a=m.fighters[side]
	var b=m.fighters[1-side]
	var row={"side":side,"guard":guard,"line":zone,"heavy":heavy,"boost":boost,"zone":"miss","damage":0,"load":0}
	var height=0.0
	var impact=-1
	for tick in 1800:
		if tick%12==0:
			height=Model.flank_position(b).y if zone=="flank" else Model.body_position(b).y
		m.set_controls(side,Model.aim_for_height122(a,height),.12,boost,DT,.43)
		# Disable just the return contact. An elevated tip can still clip
		# the opposite lane when the defender is already reeling.
		b.acted=true
		m.set_controls(1-side,-.67,0.0,true,DT,guard)
		m.step(DT)
		for event in m.drain_events():
			if event.type!="hit":continue
			if event.attacker!=side:failures.append(["unexpected counter",side]);continue
			impact=tick
			row.merge({"zone":event.zone,"damage":event.damage,"load":event.get("body_load133",0),
				"speed":a.speed,"target_speed":b.speed,"direct":event.get("direct_load133",0),"shield_after":b.shield,
				"guard_at_hit":b.guard,"glance":event.glanced,"broke":event.broke},true)
		if (impact>=0 and tick-impact>=115) or m.phase in ["turn","ended"] or m.pass_number>1:break
	row.fall=b.unseated
	if not is_finite(b.hp) or b.dead:failures.append("invalid result")
	if boost and ((guard==.43 and zone=="body") or (guard==0.0 and zone=="flank")) and row.zone!="shield":
		failures.append(["lost chosen guard",row])
	if not heavy and zone=="flank" and guard>=.43:
		if row.zone!="flank" or (boost and row.damage<55.0) or (not boost and (row.damage>32 or row.fall)):
			failures.append(["open waist or pace regression",row])
	rows.append(row)
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures}))

func run():
	gs=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path=="" or FileAccess.file_exists(path) or not gs.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	for heavy in [false,true]:
		for side in [0,1]:
			for guard in [.43,0.0,1.0]:
				for zone in ["flank","body"]:
					play(side,guard,zone,heavy,true)
					await process_frame
			play(side,1.0,"flank",heavy,false)
			await process_frame
	if rows.size()!=28 or rows.all(func(row):return row.zone=="miss"):failures.append("incomplete field")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures,"complete":true}))
	quit(0 if failures.is_empty() else 1)
