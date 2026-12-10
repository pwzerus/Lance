extends SceneTree
const Model=preload("res://scripts/core/joust_match.gd")
const Catalog=preload("res://scripts/core/catalogue.gd")
const Condition=preload("res://scripts/core/horse_condition.gd")

func _initialize()->void:call_deferred("run")

func run()->void:
	var report:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args():
		quit(2)
		return
	var items=Catalog.load_items()
	var rows:=[]
	var failures:=[]
	for horse in ["horse_steady","horse_courser"]:
		for kit in ["starter","heavy"]:
			var equip:Dictionary=root.get_node("GameState").default_profile().equipped.duplicate()
			if kit=="heavy":equip.merge({"armor":"de_armor_5","helmet":"de_helmet_5","shield":"de_shield_5","lance":"de_lance_stout_5","caparison":"caparison_velvet"},true)
			equip.horse=horse
			var stats=Catalog.stats(items,equip)
			var f:Dictionary=Model.new("arena",stats,stats,127).fighters[0]
			f.gait_moving=true
			for speed in [150,300,450]:
				f.speed=speed
				var low:=INF
				var high:=-INF
				var lag2:=0.0
				var largest_step:=0.0
				var first:=0.0
				var prior:=0.0
				for i in range(720):
					f.gait_phase=TAU*i/720.0
					var pose=Model.gait_pose(f)
					var y:float=pose.offset.y
					if i==0:first=y
					else:largest_step=maxf(largest_step,absf(y-prior))
					prior=y
					low=minf(low,y)
					high=maxf(high,y)
					lag2+=pow(float(pose.rider_offset.y),2)
				largest_step=maxf(largest_step,absf(prior-first))
				if not is_finite(high-low) or high<=low or largest_step>1:failures.append([horse,kit,speed])
				rows.append({"horse":horse,"kit":kit,"load_kg":Condition.load_kg(stats),"speed":speed,"horse_ptp":high-low,"rider_lag_rms":sqrt(lag2/720.0),"maximum_phase_step":largest_step})
	var file=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows},"\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
