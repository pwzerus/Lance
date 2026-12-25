extends SceneTree
## BODY-163 anatomy and contact audit over whole bouts. Real rules, real AI on
## one side and an erratic scripted rider on the other. Measures the arms that
## are drawn, not the simulation anchors. Scripted riding is not a playtest.
const Model = preload("res://scripts/core/joust_match.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
const Fall = preload("res://scripts/visual/fallen_rider.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const AI = preload("res://scripts/core/opponent_ai.gd")
const DT = 1.0/120.0
var failures: Array = []
var kinds: Dictionary = {}
var ticks = {"riding":0,"falling":0}
var ranges: Dictionary = {}
var folder = ""
var shots = false
var film: Array = []
var reel: Array = []
var context: Array = []
var bouts: Array = []
var rules
var phase_before = ""

func _initialize(): call_deferred("run")

func note(kind: String, value: float, detail) -> bool:
	var row = kinds.get(kind,{"ticks":0,"bouts":{},"worst":INF,"at":[]})
	row.ticks += 1
	row.bouts[str(context[0])] = int(row.bouts.get(str(context[0]),0))+1
	var fresh = value<float(row.worst)-1.5
	if value<float(row.worst):
		row.worst = value
		row.at = context.duplicate()+[detail]
	kinds[kind] = row
	return fresh

func span(name_value: String, value: float) -> void:
	var r = ranges.get(name_value,[INF,-INF])
	ranges[name_value] = [minf(r[0],value),maxf(r[1],value)]

static func gap_between(a: Array, b: Array) -> float:
	var gap = INF
	for i in range(a.size()-1):
		for j in range(b.size()-1):
			var pair = Geometry2D.get_closest_points_between_segments(a[i],a[i+1],b[j],b[j+1])
			gap = minf(gap,pair[0].distance_to(pair[1]))
	return gap

## Everything in the torso frame, mirrored so that forward is +x.
func chains(view, pose: Dictionary) -> Dictionary:
	var inv = Transform2D(pose.torso_transform).affine_inverse()
	var mirror = Vector2(float(view.fighter.direction),1)
	var out = {}
	for side in ["right","left"]:
		var arm = Rider._arm_in_space(pose[side],inv)
		view._tailor_arm140(side,arm,inv)
		out[side] = [Vector2(arm.shoulder)*mirror,Vector2(arm.elbow)*mirror,Vector2(arm.palm140)*mirror]
		if side=="right" and arm.has("shaft140"):
			var base = Vector2(arm.weapon_base145)
			var axis = Vector2(arm.shaft140)
			out.shaft = [(base-axis*float(arm.pocket_depth148))*mirror,(base+axis*float(arm.weapon_length145))*mirror]
	return out

func inspect(view, pose: Dictionary, phase: String, last: Dictionary) -> Dictionary:
	ticks[phase] += 1
	var c = chains(view,pose)
	var bad = []
	var gap = gap_between(c.right,c.left)
	span(phase+" arm gap",gap)
	# Sleeves are about 17 wide. Below that the drawn arms overlap.
	if gap<.1 and note(phase+" arms cross",-c.right[2].distance_to(c.left[2]),str(c)): bad.append("cross")
	elif gap<17.0 and gap>=.1 and note(phase+" sleeves overlap",gap,str(c)): bad.append("overlap")
	span(phase+" hands apart",c.right[2].distance_to(c.left[2]))
	for side in ["right","left"]:
		var a = c[side]
		var upper = a[1]-a[0]
		var lower = a[2]-a[1]
		var angle = rad_to_deg(absf((-upper).angle_to(lower)))
		span(phase+" "+side+" elbow angle",angle)
		span(phase+" "+side+" upper arm",upper.length())
		span(phase+" "+side+" forearm",lower.length())
		if angle<24.0 and note(phase+" "+side+" elbow folded shut",angle,str(a)): bad.append("fold")
		if last.has(side):
			for i in 3:
				var jump = a[i].distance_to(last[side][i])
				span(phase+" "+side+" joint step",jump)
				if jump>9.0 and note(phase+" "+side+" joint jumps",-jump,[i,str(last[side]),str(a),condition(view.fighter)+" support %.2f swing %.2f" % [view.arm_support145,view.free_swing146]]): bad.append("jump")
	if phase=="riding":
		if c.right[2].x<3.0 and note("right hand past the chest",c.right[2].x,str(c)): bad.append("side")
		if c.right[1].x<=c.left[1].x and note("elbows on wrong sides",c.right[1].x-c.left[1].x,str(c)): bad.append("elbows")
		if c.has("shaft"):
			var reach = [c.shaft[0],c.right[2]+(c.shaft[1]-c.right[2]).normalized()*70.0]
			var cut = gap_between(reach,c.left)
			span("shaft to shield arm",cut)
			if cut<8.0 and note("lance runs through shield arm",cut,str(c)): bad.append("shaft")
			var head = Transform2D(pose.torso_transform).affine_inverse()*Rider.head_transform(pose,view.fighter).origin
			head = (head+Vector2(0,-20))*Vector2(float(view.fighter.direction),1)
			var clear = Geometry2D.get_closest_point_to_segment(head,c.shaft[0],c.shaft[1]).distance_to(head)
			span("shaft to own head",clear)
	if not bad.is_empty() and shots: await capture(view,pose,phase,"_".join(bad))
	return c

func condition(f: Dictionary) -> String:
	return "%s pass %d broken %s acted %s compression %.1f ko %s aim %.2f guard %.2f lean %.2f" % [rules.phase,rules.pass_number,f.broken,f.acted,float(f.get("lance_compression",0)),f.get("ko",false),f.aim,f.guard,f.lean]

## The real falling node on its own floor line, as the game draws it.
func frame_fall(fall) -> void:
	fall.show()
	var line = Line2D.new()
	line.points = [Vector2(-900,fall.ground_y),Vector2(900,fall.ground_y)]
	line.position.x = fall.position.x
	line.width = 1.0
	root.add_child(line)
	root.canvas_transform = Transform2D(0.0,Vector2.ONE*2.2,0.0,Vector2(480,560)-Vector2(fall.position.x,fall.ground_y)*2.2)
	fall.visual.queue_redraw()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var picture = root.get_texture().get_image()
	picture.resize(384,288,Image.INTERPOLATE_LANCZOS)
	reel.append(picture)
	fall.hide()
	line.queue_free()

func capture(view, _pose: Dictionary, phase: String, label: String) -> void:
	var stage = Node2D.new()
	root.add_child(stage)
	var copy = Rider.new()
	var f = view.fighter.duplicate(true)
	if view.fighter.has("_body_pose115"): f._body_pose115 = view.fighter._body_pose115
	copy.fighter = f
	for key in ["detached_pose","detached_legs","guard_reach149","arm_support145","free_swing146","hand_open145","impact_recoil","lance_recoil","shield_recoil","detached_lance_visible","moving"]:
		copy.set(key,view.get(key))
	if copy.detached_pose.is_empty(): copy._process(.0001)
	copy.set_process(false)
	stage.scale = Vector2.ONE*3.0
	var centre = Vector2.ZERO
	if phase=="riding": centre = Model.rider_origin(f)-Vector2(f.x,f.lane_y)
	stage.position = Vector2(480,430)-centre*3.0
	stage.add_child(copy)
	copy.queue_redraw()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s_%d_%d_%d.png" % [folder,phase,label,context[0],context[1],context[2]])
	stage.queue_free()

func bout(number: int, run_seed: int) -> void:
	var state = root.get_node("GameState")
	var level = Campaign.level(state.items,number)
	var other = Campaign.level(state.items,(number*7+run_seed*13)%80+1)
	var m = Model.new("war" if run_seed%2 else "arena",Catalogue.stats(state.items,other.equipment),Catalogue.stats(state.items,level.equipment),number*100+run_seed)
	rules = m
	phase_before = ""
	var ai = AI.new()
	ai.configure(level.ai)
	var rng = RandomNumberGenerator.new()
	rng.seed = number*31+run_seed
	var play = RandomNumberGenerator.new()
	play.seed = number*17+run_seed
	var views = []
	var last = [{},{}]
	for i in 2:
		var view = Rider.new()
		view.fighter = m.fighters[i]
		view.set_process(false)
		view.hide()
		root.add_child(view)
		views.append(view)
	var falls = [null,null]
	var struck = {}
	var inside = {}
	var where = {}
	var aim = 0.0
	var lean = 0.0
	var guard = .43
	var row = {"level":number,"seed":run_seed,"mode":m.mode,"hits":0,"falls":0,"through":0}
	var tail = 0
	for tick in 14000:
		context = [number,run_seed,tick,-1]
		if tick%48==0:
			aim = play.randf_range(-.42,.28)
			lean = [-.72,0.0,.52,0.0][play.randi_range(0,3)]
			guard = [0.0,.43,1.0][play.randi_range(0,2)]
		var me = m.fighters[0]
		var foe = m.fighters[1]
		if m.phase=="charge":
			var spot = [Model.head_position(foe),Model.body_position(foe),Model.flank_position(foe)][(number+m.pass_number)%3].y
			var gap = foe.x-me.x
			# Half of each pass wanders, the last stretch aims like a player.
			m.set_controls(0,aim if gap>620 or run_seed%3==2 else Model.aim_for_height122(me,spot),lean,gap<1700 and gap>0,DT,guard)
			ai.update(m,1,1,DT,rng)
		m.step(DT)
		if m.phase!=phase_before: last = [{},{}]
		phase_before = m.phase
		for event in m.drain_events():
			if event.type=="hit":
				row.hits += 1
				struck[[int(event.attacker),int(m.pass_number)]] = true
				var view = views[int(event.defender)]
				if falls[int(event.defender)]==null: view.receive_contact(event)
				var strength = clampf(float(event.get("impulse",0))/75.0,.15,1.0)
				var striker = views[int(event.attacker)]
				striker.receive_lance_contact(strength)
				# The same visible strike response battle.gd starts.
				striker.guard_target148 = Vector2.ZERO
				striker.tip_offset148 = Vector2.ZERO
				striker.strike_age148 = INF
				striker.guard_age148 = INF
				if not event.broke and not striker.fighter.broken:
					if event.zone!="shield":
						striker.strike_age148 = 0.0
						striker.strike_vector148 = Vector2(event.position)-Model.hand_position(striker.fighter)
						striker.strike_roll148 = (-1.0 if event.zone=="head" else 1.0)*lerpf(.055,.22,strength)
					elif event.has("contact_local"):
						var target = m.fighters[int(event.defender)]
						var shift = Rider.guard_offset148(target)+Rider.rim_delta155(target,event.contact_local)
						striker.tip_offset148 = Model.shield_transform(target)*Vector2(event.contact_local)+shift-Model.tip_position(striker.fighter)
						striker.guard_local148 = event.contact_local
						striker.guard_age148 = 0.0
						striker.slip148 = (1.0 if event.contact_local.y>12.0 else -1.0)*lerpf(54.0,118.0,strength)
			if event.type in ["hit","unseat"]:
				var i = int(event.defender)
				if falls[i]==null and (event.type=="unseat" or bool(event.get("unseated",event.ko))):
					row.falls += 1
					m.fighters[i].unseated = true
					var e = event.duplicate(true)
					e.direction = int(event.direction) if event.type=="unseat" else int(m.fighters[int(event.attacker)].direction)
					var fall = Fall.new()
					fall.hide()
					root.add_child(fall)
					fall.set_process(false)
					fall.setup(m.fighters[i],e,views[i],m.take_body115(i))
					falls[i] = fall
					last[i] = {}
		for i in 2:
			context[3] = i
			if falls[i]!=null:
				var fall = falls[i]
				if fall.settled: continue
				fall.visual._advance_recoil(DT)
				fall.advance(DT)
				last[i] = await inspect(fall.visual,fall.visual.detached_pose,"falling",last[i])
				if shots and int(film[0] if film.size()==2 else -1)==number and int(film[1])==run_seed and int(round(fall.age/DT))%10==0: await frame_fall(fall)
				var ground = Transform2D(fall.rotation,fall.position)*Transform2D(fall.visual.detached_pose.torso_transform)*Transform2D(0.0,Vector2(float(fall.fighter.direction),1),0.0,Vector2.ZERO)
				for side in ["right","left"]:
					for joint in [1,2]:
						var sunk = (ground*Vector2(last[i][side][joint])).y+8.0-fall.ground_y
						span("falling "+side+" sleeve below ground",sunk)
						if sunk>3.0: note("sleeve in the ground",-sunk,[side,joint,fall.age])
				var deep = fall.position.y+fall.lowest_body_point()-fall.ground_y
				span("falling depth below ground",deep)
				if deep>6.0: note("body under the ground",-deep,fall.age)
				if fall.settled: span("falling seconds",fall.age)
			else:
				var f = m.fighters[i]
				views[i].fighter = f
				views[i].position = Vector2(f.x,f.lane_y)
				views[i]._advance_recoil(DT)
				if views[i].strike_age148<.32: views[i].strike_age148 += DT
				if views[i].guard_age148<.56: views[i].guard_age148 += DT
				views[i].follow_guard148(m.fighters[1-i],Rider.guard_offset148(m.fighters[1-i]))
				if views[i].guard_age148>0.0: views[i].tip_offset148 = views[i].tip_offset148.move_toward(views[i].guard_target148,DT*(1850.0 if views[i].guard_age148<.56 else 960.0))
				last[i] = await inspect(views[i],Rider.arm_pose(f),"riding",last[i])
				# Does a whole lance pass through a rider without a contact?
				var target = m.fighters[1-i]
				if falls[1-i]==null and not f.broken and not struck.has([i,int(m.pass_number)]) and m.phase=="charge":
					var point = Model.tip_position(f)
					var trunk = Transform2D(Rider.arm_pose(target).torso_transform)
					if Geometry2D.is_point_in_polygon(trunk.affine_inverse()*point,PackedVector2Array([Vector2(-26,-76),Vector2(26,-76),Vector2(22,-12),Vector2(-22,-12)])):
						inside[[i,int(m.pass_number)]] = int(inside.get([i,int(m.pass_number)],0))+1
						where[[i,int(m.pass_number)]] = condition(f)+" foe guard %.2f gap %.0f acted %s local %s tip %s body %s flank %s head %s" % [target.guard,target.x-f.x,f.acted,trunk.affine_inverse()*point,point,Model.body_position(target),Model.flank_position(target),Model.head_position(target)]
		if m.phase=="ended":
			tail += 1
			if tail>600 or (falls[0]==null or falls[0].settled) and (falls[1]==null or falls[1].settled): break
	for key in inside:
		if inside[key]>=2 and not struck.has(key):
			row.through += 1
			context[3] = key[0]
			note("lance inside a rider, no contact",-float(inside[key]),where[key])
	for i in 2:
		if falls[i]!=null:
			if not falls[i].settled: note("fall never settled",-falls[i].age,i)
			falls[i].queue_free()
		views[i].queue_free()
	bouts.append(row)
	await process_frame

func run():
	var state = root.get_node("GameState")
	var first = 1
	var step = 4
	var seeds = 2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
		if arg.begins_with("--first="): first = int(arg.trim_prefix("--first="))
		if arg.begins_with("--step="): step = int(arg.trim_prefix("--step="))
		if arg.begins_with("--film="): film = Array(arg.trim_prefix("--film=").split(","))
		if arg.begins_with("--seeds="): seeds = int(arg.trim_prefix("--seeds="))
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"): quit(2); return
	DirAccess.make_dir_recursive_absolute(folder)
	shots = DisplayServer.get_name()!="headless"
	root.size = Vector2i(960,720)
	var began = Time.get_ticks_msec()
	for n in range(first,81,step):
		for s in seeds: await bout(n,s)
	if not reel.is_empty():
		var sheet = Image.create(384*5,288*ceili(reel.size()/5.0),false,Image.FORMAT_RGB8)
		for i in reel.size():
			reel[i].convert(Image.FORMAT_RGB8)
			sheet.blit_rect(reel[i],Rect2i(0,0,384,288),Vector2i(384*(i%5),288*floori(i/5.0)))
		sheet.save_jpg(folder+"/fall.jpg",.85)
	for key in kinds: kinds[key].bouts = kinds[key].bouts.size()
	var strict = ["riding arms cross","elbows on wrong sides","right hand past the chest","lance runs through shield arm","falling arms cross","sleeve in the ground","body under the ground","fall never settled","lance inside a rider, no contact"]
	for key in strict: if kinds.has(key): failures.append(key)
	var passed = failures.is_empty()
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"failures":failures,"ticks":ticks,"kinds":kinds,"ranges":ranges,"bouts":bouts},"\t"))
	print("BODY163 passed=",passed," ",failures," bouts=",bouts.size()," ticks=",ticks," seconds=",(Time.get_ticks_msec()-began)/1000.0)
	quit(0 if passed else 1)
