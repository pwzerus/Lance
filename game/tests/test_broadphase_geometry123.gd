extends SceneTree
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const Clone=preload("res://tests/test_solver_pair115.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var report="";var reference="";var candidate=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
		if arg.begins_with("--reference="):reference=arg.trim_prefix("--reference=")
		if arg.begins_with("--candidate="):candidate=arg.trim_prefix("--candidate=")
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var old_script=load(reference);var new_script=load(candidate)
	if old_script==null or new_script==null or not old_script.can_instantiate() or not new_script.can_instantiate():quit(2);return
	var items=Catalogue.load_items();var failures=[];var checks=0;var contacts=0
	var rng=RandomNumberGenerator.new();rng.seed=123505
	for armor in ["it_armor_0","de_armor_5"]:
		for facing in [-1,1]:
			var stats=Catalogue.stats(items,{"armor":armor,"helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"})
			var model=Model.new("war",stats,stats,123505)
			model.fighters[0].direction=facing;model._ensure_body115(0)
			var a=Clone.clone_body115(model.bodies115[0].body,old_script)
			var b=Clone.clone_body115(model.bodies115[0].body,new_script)
			for i in range(1500):
				a.x=Vector2(rng.randf_range(-1500,1500),rng.randf_range(-500,500));a.theta=rng.randf_range(-PI,PI)
				a.pelvis_x=a.x+Vector2(rng.randf_range(-160,160),rng.randf_range(-160,160));a.pelvis_theta=rng.randf_range(-PI,PI)
				a.p[a.KNEE_N]=a.pelvis_x+Vector2(rng.randf_range(-170,170),rng.randf_range(-170,170))
				b.x=a.x;b.theta=a.theta;b.pelvis_x=a.pelvis_x;b.pelvis_theta=a.pelvis_theta;b.p[b.KNEE_N]=a.p[a.KNEE_N]
				var old=a._thigh_geometry123();var next=b._thigh_geometry123();checks+=1
				if not old.is_empty():contacts+=1
				if old!=next:failures.append({"armor":armor,"facing":facing,"case":i});break
	var output=FileAccess.open(report,FileAccess.WRITE)
	output.store_string(JSON.stringify({"passed":failures.is_empty() and checks==6000,"checks":checks,"contact_cases":contacts,"failures":failures,"reference_sha256":FileAccess.get_sha256(reference),"candidate_sha256":FileAccess.get_sha256(candidate),"scope":"Exact thigh query comparison across captured light/heavy outlines, both facings and seeded independent poses; no naturalness or FPS claim."},"\t"));output.close()
	quit(0 if failures.is_empty() and checks==6000 else 1)
