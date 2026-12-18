extends SceneTree
## Local camera strips, using live rider nodes, actual aim/guard filtering
## and real fall poses. The fall is an isolated impulse fixture, not a match.
const Model=preload("res://scripts/core/joust_match.gd")
const Rider=preload("res://scripts/visual/rider_view.gd")
const Fall=preload("res://scripts/visual/fallen_rider.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
var folder=""
var failed=[]
var samples=[]
var sheets=[]

func _initialize():call_deferred("run")

func strip(label:String, ticks:Array, falling:bool, armor:bool):
	var sheet=Image.create(1440,720,false,Image.FORMAT_RGBA8)
	var state=root.get_node("GameState")
	var gear=state.default_profile().equipped
	if armor:
		gear.armor="eng_armor_2"
		gear.helmet="eng_helmet_2"
	var stats=Catalogue.stats(state.items,gear)
	if label=="plate":
		stats.lance_era=3
		stats.lance_quality=4
		stats.lance_type="stout"
	var model=Model.new("arena",stats,stats,145)
	var rows=[]
	for side in 2:
		var f=model.fighters[side]
		f.x=0.0 if falling else f.x
		f.lane_y=0.0
		f.guard=.43 if falling else .0
		f.aim=-.08
		f.speed=430 if falling else 0
		f.gait_moving=falling
		model._ensure_body115(side)
		var area=Control.new()
		root.add_child(area)
		area.clip_contents=true
		area.size=Vector2(360,360)
		area.position.y=side*360
		var stage=Node2D.new()
		area.add_child(stage)
		stage.scale=Vector2.ONE*(1.12 if falling else 1.85)
		var actor=Rider.new()
		actor.fighter=f
		if falling:
			var fall=Fall.new()
			stage.add_child(fall)
			fall.setup(f,{"zone":"body" if side==0 else "head","impulse":105.0,"direction":-int(f.direction),"ko_reason":"impact","attacker_speed":510.0,"defender_speed":430.0},actor)
			actor.free()
			actor=fall
		else:
			stage.add_child(actor)
			actor.moving=true
		actor.set_process(false)
		rows.append([stage,actor,area])
	var tick=0
	var col=0
	for stop in ticks:
		while tick<stop:
			tick+=1
			if falling:
				for row in rows:row[1].advance(1.0/120)
			else:
				for i in 2:
					var raised=tick<130
					model.set_controls(i,-.38 if raised else .27,-.65 if raised else .5,false,1.0/120,1.0 if raised else .0)
				model.step(1.0/120)
		for i in 2:
			var f=model.fighters[i]
			var row=rows[i]
			if falling:
				row[0].position=Vector2(180,194)-row[1].position*row[0].scale
				# This sheet advances the skeleton by hand. Inspect freely
				# simulated weapons separately with the live Battle test.
				if is_instance_valid(row[1].loose_lance):row[1].loose_lance.hide()
				row[1].visual.queue_redraw()
			else:
				row[0].position=Vector2(180,290)-(Model.rider_origin(f)-Vector2(f.x,f.lane_y))*row[0].scale
				row[1]._process(.016)
				row[1].queue_redraw()
				samples.append([tick,i,f.guard,f.lean,f.aim])
		await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_width()<360 or image.get_height()<720:failed.append("capture size")
		for side in 2:
			var occupied=0
			for x in range(45,315,12):
				for y in range(45,315,12):
					if image.get_pixel(x,y+360*side)!=image.get_pixel(1,1):occupied+=1
			if occupied<26:failed.append(["blank",label,col,side])
		sheet.blit_rect(image,Rect2i(0,0,360,720),Vector2i(col*360,0))
		col+=1
	if sheet.save_png(folder+"/"+label+".png")!=OK:failed.append(label)
	sheets.append(label)
	for row in rows:row[2].queue_free()
	await process_frame

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(720,720)
	root.content_scale_size=Vector2i(720,720)
	RenderingServer.set_default_clear_color(Color("435253"))
	await process_frame
	await strip("raise",[0,21,53,115],false,false)
	await strip("lower",[130,163,197,260],false,false)
	await strip("armor",[42,111,173,260],false,true)
	await strip("plate",[0,113,169,259],false,true)
	await strip("release",[0,12,23,40],true,false)
	await strip("land",[35,65,107,240],true,true)
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failed.is_empty(),"failures":failed,"sheets":sheets,"samples":samples}))
	print("POSE145 ",sheets," ",failed)
	quit(0 if failed.is_empty() else 1)
