extends SceneTree
## Repeat a measured approach for each catalogue mount. Same rider, kit and commands.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")

func _initialize()->void:call_deferred("run")

func run()->void:
	var report:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args():
		quit(2)
		return
	var items=Catalogue.load_items()
	var rows:=[]
	var failures:=[]
	for item in items:
		if item.get("slot","")!="horse":continue
		var equipment:Dictionary=root.get_node("GameState").default_profile().equipped.duplicate()
		equipment.horse=item.id
		var stats=Catalogue.stats(items,equipment)
		var samples:={}
		for policy in ["cruise","hold","release"]:
			var model=Model.new("arena",stats,stats,128)
			model.phase="charge"
			# Extend the straight for measurement beyond normal first contact.
			model.fighters[1].x=30000
			var rider:Dictionary=model.fighters[0]
			var frames:=[]
			for tick in range(480):
				rider.boost=policy=="hold" or (policy=="release" and tick<120)
				model.step(1.0/60)
				if tick in [29,59,119,179,479]:frames.append([snappedf(rider.speed,.1),snappedf(rider.stamina,.1)])
			samples[policy]=frames
		if samples.hold[1][0]<samples.cruise[1][0]*1.4:failures.append([item.id,"launch"])
		if samples.release[3][0]>=samples.hold[3][0] or samples.release[3][1]<=samples.hold[3][1]:failures.append([item.id,"release"])
		if samples.hold[4][1]>=65:failures.append([item.id,"sustained cost"])
		rows.append({"horse":item.id,"samples":samples})
	if rows.size()!=10:failures.append("horse count")
	var output=FileAccess.open(report,FileAccess.WRITE)
	output.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows},"  "))
	output.close()
	quit(0 if failures.is_empty() else 1)
