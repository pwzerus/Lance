extends SceneTree
## Compare the cached separating face with the pre-PERF-126 full SAT query.
## Alternating nearby and unrelated poses exercises both cache hits and misses.
const Model = preload("res://scripts/core/joust_match.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Clone = preload("res://tests/test_solver_pair115.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var report := ""
	var reference := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--reference="):reference=arg.trim_prefix("--reference=")
	if report.is_empty() or FileAccess.file_exists(report) or not FileAccess.file_exists(reference) or not "--test-profile" in OS.get_cmdline_user_args():
		quit(2)
		return
	var previous=load(reference)
	if previous==null or not previous.can_instantiate():
		quit(2)
		return
	var items=Catalogue.load_items()
	var rng:=RandomNumberGenerator.new()
	rng.seed=126917
	var checks:=0
	var contacts:=0
	var failures:=[]
	for armor in ["it_armor_0","de_armor_5"]:
		var equipment={"armor":armor,"helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay"}
		var stats=Catalogue.stats(items,equipment)
		var model=Model.new("arena",stats,stats,41)
		for side in range(2):
			model._ensure_body115(side)
			var current=model.bodies115[side].body
			var old=Clone.clone_body115(current,previous)
			for pose in range(1800):
				if pose%3==0:
					current.x=Vector2(rng.randf_range(-1500,1500),rng.randf_range(-500,500))
					current.theta=rng.randf_range(-PI,PI)
					current.pelvis_x=current.x+Vector2(rng.randf_range(-65,65),rng.randf_range(-65,65))
					current.pelvis_theta=rng.randf_range(-PI,PI)
				else:
					current.pelvis_x+=Vector2(rng.randf_range(-2,2),rng.randf_range(-2,2))
					current.pelvis_theta+=rng.randf_range(-.1,.1)
				old.x=current.x
				old.theta=current.theta
				old.pelvis_x=current.pelvis_x
				old.pelvis_theta=current.pelvis_theta
				var expected:Dictionary=old._trunk_geometry123()
				var actual:Dictionary=current._trunk_geometry123()
				checks+=1
				if not expected.is_empty():contacts+=1
				if expected!=actual:
					failures.append({"armor":armor,"side":side,"pose":pose,"expected":expected,"actual":actual})
					break
	var passed:=checks==7200 and failures.is_empty() and contacts>0 and contacts<checks
	var result={"passed":passed,"checks":checks,"contacts":contacts,"failures":failures,"reference_sha256":FileAccess.get_sha256(reference)}
	var file=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t"))
	file.close()
	quit(0 if passed else 1)
