extends "test_body114.gd"
## Captured real-game bodies: decorative cloth floor contact must not lift
## the physical body, alter the upper armour, or pop when crossing the floor.
func run() -> void:
	var audit=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--audit="):audit=arg.trim_prefix("--audit=")
	if audit.is_empty() or report_path.is_empty() or FileAccess.file_exists(report_path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	var input:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(audit))
	var corrected=0;var maximum=0.0
	for sample in input.bodies:
		var source_path:String=sample.path
		if not source_path.is_absolute_path():source_path=audit.get_base_dir().path_join(source_path)
		if FileAccess.get_sha256(source_path)!=sample.sha256:
			check(false,"Captured input hash matches",sample)
			continue
		var saved:Dictionary=FileAccess.open(source_path,FileAccess.READ).get_var()
		var body=Body.new()
		for key in saved.body:
			if key not in ["fast_joints115","fast_bones115","posterior_pairs115"]:body.set(key,saved.body[key])
		body.compile_joints115()
		var actor=Fallen.new();root.add_child(actor)
		actor.setup(saved.fighter,{"zone":saved.zone,"direction":saved.direction,"impulse":saved.strength*110},null,
			{"body":body,"captured":saved.captured,"snapshot":saved.snapshot,"previous_snapshot":saved.snapshot,"current_snapshot":saved.snapshot})
		actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
		var view=actor.visual;var pose:Dictionary=view.detached_pose
		view.torso_deform115=pose.get("pelvis_deform",Transform2D.IDENTITY)
		view.cloth_torso_frame117=Transform2D(actor.rotation,actor.position)*Transform2D(pose.torso_transform)
		view.cloth_up117=view.cloth_torso_frame117.affine_inverse().basis_xform(Vector2.UP)
		var initial_x=body.x;var initial_p=body.p.duplicate();var initial_v=body.v
		var max_depth=0.0;var min_area=INF
		var vertices=PackedVector2Array()
		for row in range(7):
			for column in range(2):
				var source=Vector2(-47,-94)+Vector2(column,row/6.0)*Vector2(94,104)
				view.cloth_floor117=INF
				var before=view._torso_surface_point(source)
				view.cloth_floor117=actor.ground_y
				var after=view._torso_surface_point(source)
				vertices.append(after)
				var world=view.cloth_torso_frame117*after
				check(world.is_finite(),"Cloth geometry remains finite",sample)
				if source.y>=-28:
					max_depth=maxf(max_depth,(view.cloth_torso_frame117*before).y-actor.ground_y)
					check(world.y<=actor.ground_y+.0001,"Lower cloth stays above floor",sample)
				else:check(before.is_equal_approx(after),"Upper armour stays unchanged",sample)
				view.cloth_torso_frame117.origin.y+=.25
				var next=view.cloth_torso_frame117*view._torso_surface_point(source)
				check(world.distance_to(next)<=.251,"Floor entry is continuous",sample)
				view.cloth_torso_frame117.origin.y-=.25
		for row in range(6):
			var a=row*2
			min_area=minf(min_area,absf((vertices[a+1]-vertices[a]).cross(vertices[a+3]-vertices[a])))
		var leg_frame=Transform2D(actor.rotation,actor.position)*Transform2D(Vector2(int(saved.fighter.direction),0),Vector2.DOWN,Vector2.ZERO)
		var flap_depth=0.0
		for side in ["near","far"]:
			var leg:Dictionary=view.detached_legs[side]
			for source in [Vector2(687,633),Vector2(891,633),Vector2(891,750),Vector2(687,750)]:
				var before=Rider.leg_patch_point113(source,Vector2(749,663),Vector2(823,748),leg.hip,leg.knee,.30)
				var after=Rider.cloth_contact117(before,leg_frame,actor.ground_y)
				var world=leg_frame*after
				flap_depth=maxf(flap_depth,(leg_frame*before).y-actor.ground_y)
				check(world.is_finite() and world.y<=actor.ground_y+.0001,"Side flaps stay above floor",sample)
				check(absf(world.x-(leg_frame*before).x)<.0001,"Cloth contact has no lateral snap",sample)
		max_depth=maxf(max_depth,flap_depth)
		var shield_back=-INF
		if float(saved.fighter.get("shield",0.0))>0.0:
			var shield_frame=Transform2D(actor.rotation,actor.position)*Transform2D(pose.shield_transform)
			var thickness=9.0 if str(saved.fighter.stats.get("shield_class",""))=="heavy" else 3.5
			for point in Rider.Shield.polygon(str(saved.fighter.stats.get("shield_shape","kite")),float(saved.fighter.stats.get("shield_scale",1.0))):
				shield_back=maxf(shield_back,(shield_frame*(point+Vector2(-thickness,3))).y-actor.ground_y)
		check(body.x==initial_x and body.p==initial_p and body.v==initial_v,"Cloth does not move physical body",sample)
		if max_depth>.1:corrected+=1
		maximum=maxf(maximum,max_depth)
		rows.append({"sample":sample,"previous_penetration":max_depth,"side_flap_penetration":flap_depth,"min_triangle_area":min_area,"shield_back_depth":shield_back if is_finite(shield_back) else null})
		actor.free()
	check(corrected>0,"Regression contains an actually penetrating skirt")
	FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"examples":examples,"rows":rows,"corrected_bodies":corrected,"maximum_previous_penetration":maximum,"scope":"Headless geometry of unchanged captured bodies. Cloth-only projection, continuity and body-state isolation; GPU screenshots verified separately."},"\t"))
	quit(0 if failures.is_empty() else 1)
