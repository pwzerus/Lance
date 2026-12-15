extends "test_load133.gd"
## Bracket the real durability cost from both sides. Only initial durability
## changes. Test true sweep, measured load, visual impact and support together.
func block134(dir,heavy,durability):
	var m=pair(dir,.43,400.0,heavy,"arena")
	var f=m.fighters[1]
	if durability>0:f.shield=durability
	var event=probe(m,M.shield_position(f).y)
	if event.get("zone")!="shield":failures.append("block missing");return {}
	m._apply_contact(event)
	return {"before":event.shield_before,"after":event.shield_after,"broke":event.shield_broke,
		"part":event.shield_supported134,"load":event.body_load133,"raw":event.impulse,"seat":event.seat_impulse}

func run():
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path=="" or FileAccess.file_exists(path) or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	items=root.get_node("GameState").items
	for dir in [1,-1]:
		for heavy in [false,true]:
			var full=block134(dir,heavy,-1)
			var cost=full.before-full.after
			if full.broke:failures.append("cannot bracket cost");continue
			var above=block134(dir,heavy,cost+.01)
			var below=block134(dir,heavy,cost-.01)
			var cracked=block134(dir,heavy,.10*cost)
			if above.broke or not below.broke:failures.append("bracket failed")
			if absf(above.load-below.load)>.1 or absf(above.seat-below.seat)>.1:failures.append("cliff on break")
			if cracked.seat<=below.seat or full.seat>=below.seat or absf(cracked.raw-full.raw)>.001:failures.append("pressure or impact")
			rows.append({"dir":dir,"heavy":heavy,"fresh":full,"above":above,"below":below,"worn":cracked})
			await process_frame
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures,"complete":true}))
	quit(0 if failures.is_empty() and rows.size()==4 else 1)
