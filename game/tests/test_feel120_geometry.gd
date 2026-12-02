extends SceneTree
## Paired mirrored fixtures isolate projected reach from AI and gear.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var stats=Catalogue.stats(state.items,state.default_profile().equipped)
	var rows=[];var failures=[]
	for target in ["head","body","flank"]:
		for speed in [210.0,480.0]:
			var model=Model.new("arena",stats,stats,12000)
			for f in model.fighters:
				f.shield=0.0
			var near_rows=[];var hits=[]
			for tick in range(3000):
				for side in range(2):
					var f=model.fighters[side];var d=model.fighters[1-side]
					var point=Model.head_position(d) if target=="head" else (Model.body_position(d) if target=="body" else Model.flank_position(d))
					var aim=asin(clampf((point.y-Model.hand_position(f).y)/Model.lance_length(f),-.629,.548))
					model.set_controls(side,aim,0.0,speed>300,1.0/120.0,.43)
				model.step(1.0/120.0)
				var gap=absf(model.fighters[0].x-model.fighters[1].x)
				if gap<600 and tick%6==0:
					var sample={"gap":gap,"t":model.time_elapsed,"sides":[]}
					for f in model.fighters:
						var hand=Model.hand_position(f);var tip=Model.tip_position(f)
						sample.sides.append({"hand":hand,"tip":tip,"head":Model.head_position(f),"horizontal_reach":absf(tip.x-hand.x),"aim":f.aim,"shaft":Model.lance_angle(f),"lane":f.lane_y})
					near_rows.append(sample)
				for event in model.drain_events():
					if event.get("type","")=="hit":
						event["t"]=model.time_elapsed;event["gap"]=gap;hits.append(event)
				if model.phase=="ended" or gap<130:break
			rows.append({"target":target,"initial_speed":speed,"samples":near_rows,"hits":hits,"result":model.result})
			if target=="head":
				var head_times={}
				for hit in hits:
					if hit.zone=="head":head_times[int(hit.attacker)]=float(hit.t)
				if head_times.size()!=2:failures.append("One mirrored head lance never reached at "+str(speed))
				elif absf(head_times[0]-head_times[1])>.05:failures.append("Mirrored head contact timing exceeded three 60Hz frames")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"scope":"Identical gear, symmetric finite target control, explicit no-shield fixture. Both head lances must reach within .05s; no human or difficulty claim.","rows":rows},"\t"))
	quit(0 if failures.is_empty() else 1)
