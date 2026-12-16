extends SceneTree
const Model137=preload("res://scripts/core/joust_match.gd")
const Kit137=preload("res://scripts/core/catalogue.gd")
const Campaign137=preload("res://scripts/core/campaign.gd")
const STEP137=1.0/120.0

var trial137

func _initialize()->void:
	call_deferred("run")

func spawn137(seed_value:int):
	var node=trial137.new()
	var state=root.get_node("GameState")
	var cfg=Campaign137.level(state.items,15)
	node.ai_controller.configure(cfg.ai)
	node.ai_rng.seed=seed_value+431
	node.match_model=Model137.new("war",Kit137.stats(state.items,state.default_profile().equipped),Kit137.stats(state.items,cfg.equipment),seed_value)
	node.match_model.phase="charge"
	return node

func run()->void:
	var path=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--report="):path=a.trim_prefix("--report=")
	if path=="" or FileAccess.file_exists(path) or not root.get_node("GameState").save_path.contains("qa_") or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	trial137=load(get_script().resource_path.get_base_dir()+"/test_fixture137.gd")
	if not trial137.can_instantiate():quit(2);return
	var bad=[]
	var rows=[]
	for seed_value in [132045,132048,132050,132055]:
		var a=spawn137(seed_value)
		var b=spawn137(seed_value)
		var frame=0
		var n=0
		var peak=0
		var early=0
		var full=0
		var before=0
		var seen=0
		while n<1450 and a.match_model.phase=="charge":
			var burst=8 if frame%29<=2 else (1 if frame%5==0 else 2)
			var prev=b.count137
			for j in range(burst):
				if a.match_model.phase!="charge":break
				var f=a.match_model.fighters
				var close=float(f[1].x)-float(f[0].x)<1550.0
				var lean=.20+.15*sin(n*.041)
				var drive=n%53<44
				for node in [a,b]:
					node.guard_slot=2 if n%83>25 else 1
					node.pointer_height_valid120=(n%79)>5
					node.pointer_height120=-191.0+28.0*sin(n*.026)
					node.pointer_aim=-.065+.031*sin(n*.15)
				a._pace_controls137(n,STEP137,lean,drive)
				b._pace_controls137(frame,STEP137,lean,drive)
				n+=1
				peak=maxi(peak,b.pending137.size())
				if close and not b.pending137.is_empty():bad.append("late input")
				if b.count137+b.pending137.size()!=n:bad.append("missing step")
				if b.pending137.is_empty():
					seen+=1
					for side in range(2):
						var fa=a.match_model.fighters[side]
						var fb=b.match_model.fighters[side]
						if fa.prev_tip!=fb.prev_tip or fa.guard!=fb.guard or fa.lean!=fb.lean or fa.hp!=fb.hp or fa.speed!=fb.speed or fa.prev_hand!=fb.prev_hand:bad.append("control order")
				if not bad.is_empty():break
			if frame==0:early=b.count137-prev
			if frame<2 and b.count137-prev>4:bad.append("second burst amplified")
			if frame==2 and b.count137-prev>8:bad.append("queue overflow amplified")
			if burst==8 and b.delayed137>before:full+=1
			before=b.delayed137
			frame+=1
			if not bad.is_empty():break
		if a.count137!=n or b.count137!=n or a.log137!=b.log137 or a.match_model.result!=b.match_model.result:bad.append("event or time mismatch")
		if peak!=8 or early!=4 or b.delayed137!=b.repaid137 or a.delayed137!=0 or full<2 or seen<100:bad.append("coverage")
		rows.append({"seed":seed_value,"ticks":n,"burst_frames":full,"compared":seen,"peak":peak,"delayed":b.delayed137,"repay":b.repaid137,"events":a.log137.size()})
		a.dispose137()
		b.dispose137()
		a.free()
		b.free()
		if not bad.is_empty():break
		await process_frame
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":bad.is_empty(),"failures":bad,"rows":rows}))
	file.close()
	quit(0 if bad.is_empty() else 1)
