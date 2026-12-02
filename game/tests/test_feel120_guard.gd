extends SceneTree
## Isolate left/right support under natural shield strikes, without an AI.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120.0
func _initialize()->void:call_deferred("run")
func run()->void:
	var path="";var rows=[];var failures=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "qa_" in root.get_node("GameState").save_path:quit(2);return
	var state=root.get_node("GameState")
	var stats=Catalogue.stats(state.items,state.default_profile().equipped)
	for defender_side in range(2):
		for lean in [0.0,.55]:
			for spur in [false,true]:
				var model=Model.new("arena",stats,stats,12061)
				for f in model.fighters:f.gait_phase=0.0
				var attacker=model.fighters[1-defender_side];var defender=model.fighters[defender_side]
				var contacts=[];var first_hit=-1.0;var initial_support=1.0;var min_support=1.0;var peak_offset=0.0
				for tick in range(4000):
					var height=Model.shield_position(defender).y
					var aim=asin(clampf((height-Model.hand_position(attacker).y)/Model.lance_length(attacker),-.629,.548))
					model.set_controls(1-defender_side,aim,0.0,spur,DT,.43)
					model.set_controls(defender_side,-.68,lean,spur,DT,.43)
					if model.phase=="ended":model.advance_terminal_pose113(DT)
					else:model.step(DT)
					min_support=minf(min_support,float(defender.get("seat_support",1)))
					peak_offset=maxf(peak_offset,absf(float(defender.get("seat_offset",0))))
					for event in model.drain_events():
						if event.get("type","") not in ["hit","unseat"]:continue
						event["t"]=model.time_elapsed
						contacts.append(event)
						if event.type=="hit" and int(event.defender)==defender_side and first_hit<0:
							first_hit=model.time_elapsed;initial_support=float(defender.get("seat_support",1))
					if first_hit>=0 and (model.time_elapsed-first_hit>2.0 or defender.unseated):break
					if first_hit<0 and model.pass_number>1:break
				var hit={}
				for event in contacts:
					if event.type=="hit" and int(event.defender)==defender_side:hit=event;break
				if hit.is_empty() or hit.zone!="shield":failures.append("Controlled shield sweep missed: "+str([defender_side,lean,spur]))
				rows.append({"side":defender_side,"lean":lean,"spur":spur,"first_hit":first_hit,"hit":hit,"contacts":contacts,"support_at_contact":initial_support,"min_support":min_support,"peak_offset":peak_offset,"unseated":defender.unseated,"hp":defender.hp})
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Natural identical-kit shield-centre strikes, neutral/braced, cruise/spur, both sides with equal gait phase. Diagnostic of support, not human win rates."},"\t"))
	quit(0 if failures.is_empty() else 1)
