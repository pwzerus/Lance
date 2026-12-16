extends "test_pipeline136.gd"
## Keep the legacy Fuzz115 gap report. A conscious rider may also be
## supported by a planted lower limb and an arm, with the trunk off the
## ground. Test this separately using real load-bearing contacts.
func run()->void:
	var args=OS.get_cmdline_user_args()
	var state=root.get_node("GameState")
	var first=0
	var count=128
	var selected:Array[int]=[]
	for arg in args:
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,128)
		if arg.begins_with("--ids="):
			for n in arg.trim_prefix("--ids=").split(","):selected.append(int(n))
	if not "--test-profile" in args or not state.save_path.contains("qa_") or report_path.is_empty() or FileAccess.file_exists(report_path):
		quit(2)
		return
	if selected.is_empty():selected.assign(range(first,first+count))
	var grounded=0
	var supported=[]
	for id in selected:
		var stage=Node2D.new()
		root.add_child(stage)
		var actor=capture136(id,state.items,stage)
		if actor!=null:
			grounded+=1
			var stable_support=0
			var highest_speed=0.0
			for tick in range(720):
				actor.advance(DT123)
				highest_speed=maxf(highest_speed,actor.velocity.length())
				stable_support=stable_support+1 if supported136(actor) else 0
				if actor.settled:break
			var gap=actor.support_gap()
			var braced=gap>14.0 and stable_support>=12
			if braced:supported.append(id)
			var b=actor.body
			var fold=b.spine_flex()+maxf(b.flex("near_hip"),b.flex("far_hip"))
			var height=b.pelvis_x.y-minf(b.p[Body117.ANKLE_N].y,b.p[Body117.ANKLE_F].y)
			var row={"id":id,"settled":actor.settled,"age":actor.age,"gap":gap,"braced":braced,
				"trunk_hip_fold":fold,"ankle_height":height,
				"conscious":actor.conscious114,"support_ticks":stable_support,"unsupported_leg":actor._unsupported_leg115(),
				"contacts":actor.body.contacts.keys(),"peak_speed":highest_speed}
			rows123.append(row)
			check(actor.settled and actor.age<=4.00001,"Late rest "+str(id))
			check(not row.unsupported_leg,"Unsupported leg "+str(id))
			# Record compressed poses for visual review. Do not treat a
			# low gap as proof of a relaxed posture.
			check(is_finite(fold) and is_finite(height),"Nonfinite pose "+str(id))
			check(gap<=14.0 or braced,"Unsupported torso "+str(id))
			if braced:
				actor.conscious114=false
				check(not supported136(actor),"Unconscious support exception "+str(id))
				actor.conscious114=true
		stage.free()
		if id%8==7:await process_frame
	check(grounded>0,"No actual fall")
	var file=FileAccess.open(report_path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"cases":selected.size(),"rows":rows123,"falls":grounded,"braced":supported,
		"failures":failures,"passed":failures.is_empty()}))
	file.close()
	print("FOLD136 ",grounded," braced ",supported," errors ",failures)
	quit(0 if failures.is_empty() else 1)

func supported136(actor)->bool:
	if not actor.conscious114 or not actor.grounded:return false
	var b=actor.body
	var arm=false
	var leg=false
	var left=INF
	var right=-INF
	for i in range(Body117.HEAD):
		if not b.contacts.has(Body117.PARTICLE_NAMES[i]):continue
		if i<=Body117.HAND_R:arm=true
		else:leg=true
		left=minf(left,b.p[i].x)
		right=maxf(right,b.p[i].x)
	var centre=b.system_centre().x
	return arm and leg and left<centre and centre<right
