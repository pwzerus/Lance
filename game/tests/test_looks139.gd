extends SceneTree
## Real rendered portraits, stride extrema and the independent catalogue.
const Art=preload("res://scripts/visual/equipment_art.gd")
const C=preload("res://scripts/core/catalogue.gd")
const Rider=preload("res://scripts/visual/rider_view.gd")
const M=preload("res://scripts/core/joust_match.gd")
const HATS=["hat_straw139","hat_cone139","hat_hood139","hat_coif139"]
const COATS=["tunic_linen139","tunic_wool139","tunic_leather139","tunic_quilt139"]
var folder=""
var failures=[]
var state
var shots=[]
var stats=[]
var previews=[]
# The cloth is drawn over the mount. Both valid textures and a successful
# PNG write can still leave behind a white quad if a RID was released.
func check_previews(image: Image, label: String):
	var count=0
	var scale_to_pixels=Vector2(image.get_size())/Vector2(root.content_scale_size)
	for icon in root.find_children("*","Control",true,false):
		if not icon.is_visible_in_tree() or icon.get("coat")!="donkey" or icon.get("style")==null:continue
		var rect:Rect2=icon.get_global_rect()
		var area=Rect2i(rect.position*scale_to_pixels,rect.size*scale_to_pixels).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
		var white=0
		var warm=0
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var c=image.get_pixel(x,y)
				if c.r>.96 and c.g>.96 and c.b>.96:white+=1
				if c.r>.28 and c.r>c.g and c.g>c.b and c.r-c.b>.07:warm+=1
		var samples=maxi(1,area.get_area())
		previews.append([label,icon.style,white,warm,samples])
		if white>samples*.10 or warm<samples*.035:
			failures.append(["missing mount",label,icon.style,str(rect),white,warm])
		count+=1
	if count!=3:failures.append(["missing cards",label,count])
func _initialize():call_deferred("run")
func capture(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_png(folder+"/"+label+".png")!=OK:failures.append("capture "+label)
	else:
		shots.append(label)
		if label.begins_with("caparison"):check_previews(image,label)

func gallery(frame:int):
	var display=Node2D.new()
	root.add_child(display)
	for row in 2:
		for col in 3:
			var index=col+row*3
			var kit=state.default_profile().equipped
			kit.helmet=HATS[index%4] if index!=4 else "helm_nasal"
			kit.armor=COATS[index%4] if index!=4 else "eng_armor_1"
			if index==5:kit.horse="horse_bay"
			var stats139=C.stats(state.items,kit)
			var m=M.new("arena",stats139,stats139,139)
			var actor=m.fighters[(row+frame)%2]
			actor.lane_y=0.0
			actor.x=0.0
			actor.gait_moving=frame>0
			actor.gait_phase=(frame*.25+index*.11)*TAU
			actor.lean=[0.0,-.7,.65,.1][frame]
			actor.aim=.08
			actor.guard=[.43,0.0,1.0,.43][frame]
			actor.speed=[0,195,399,325][frame]
			m._ensure_body115(0)
			m._ensure_body115(1)
			var anchor=Node2D.new()
			anchor.position=Vector2(240+480*col,389+405*row)
			display.add_child(anchor)
			var rider=Rider.new()
			rider.fighter=actor
			rider.moving=frame>0
			rider.scale=Vector2.ONE*1.13
			anchor.add_child(rider)
			rider.set_process(false)
			rider._process(1.0/60)
			rider.queue_redraw()
	await capture("gallery"+str(frame))
	display.queue_free()
	await process_frame

func run():
	state=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")=="" or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1440,810)
	root.content_scale_size=Vector2i(1440,810)
	RenderingServer.set_default_clear_color(Color("465953"))
	for item in state.items:
		if not item.get("common139",false):continue
		var texture=Art.item_icon(item)
		if texture==null:failures.append(item.id)
		else:stats.append([item.id,texture.get_width(),texture.get_height()])
	for frame in 4:await gallery(frame)
	var main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.1).timeout
	main.show_home()
	await create_timer(.7).timeout
	await capture("home")
	for slot in ["armor","helmet","horse","caparison"]:
		main.selected_slot=slot
		main.selected_item={}
		main.show_armory()
		await create_timer(.8).timeout
		await capture(slot)
		if slot=="helmet":
			main.selected_item=C.find(state.items,"hat_cone139")
			main._update_item_panel()
			await create_timer(.25).timeout
			await capture("cone")
		if slot=="caparison":
			main.selected_item=C.find(state.items,"caparison_linen")
			main._update_item_panel()
			await create_timer(.4).timeout
			await capture("caparison_linen")
	if stats.size()!=9 or shots.size()!=11:failures.append("missing render")
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"shots":shots,"sprites":stats,"previews":previews}))
	print("LOOKS139 ",shots.size()," ",failures)
	# Allow Main to finish its actual mixer drain. The report carries any
	# failures to the QA driver, including when the app exits successfully.
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
