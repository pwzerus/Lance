extends SceneTree
## Isolated shop, purchase/reload, preview with insufficient renown, live trial.
const Kits=preload("res://scripts/core/outfit143.gd")
const Art=preload("res://scripts/visual/equipment_art.gd")
const Book=preload("res://scripts/core/catalogue.gd")
const Groups=[["courier","dyer"],["scout","scale"],["falcon","dawn"]]
var folder=""
var failures=[]
var state
var main
var rows=[]
var count=0
func _initialize():
	call_deferred("run")

func check(ok:bool,msg:String):
	count+=1
	if not ok:failures.append(msg)

func shop():
	var ids={}
	for item in state.items:
		check(not ids.has(item.id),"duplicate "+item.id)
		ids[item.id]=true
	var original=state.default_profile()
	for a in Groups:
		for key in a:
			for group in Groups:
				for other in group:
					var mixed=original.equipped.duplicate()
					mixed.armor="coat_"+key+"158"
					mixed.helmet="hat_"+other+"158"
					var combined=Book.stats(state.items,mixed)
					check(combined.armor_art==mixed.armor and combined.helmet_art==mixed.helmet,"mix "+key+other)
					check(Art.descriptor(combined,"helmet").get("open_face",null)==(other!="dawn"),"visor "+key+other)
	for group in Groups:
		for key in group:
			state.profile=original.duplicate(true)
			state.profile.coins=9900
			var preview=Kits.quote(state.items,state.profile,key,true)
			if preview.is_empty():
				failures.append("missing "+key)
				continue
			if preview.required>0:
				state.profile.renown=preview.required-1
				check(not state.order_outfit143(key,preview.price).is_empty(),"locked "+key)
				check(state.profile.coins==9900 and preview.equipment.armor not in state.profile.owned,"grant "+key)
			state.profile.renown=preview.required
			var head=Book.find(state.items,preview.equipment.helmet)
			var coat=Book.find(state.items,preview.equipment.armor)
			check(preview.price==int(head.price+coat.price),"total "+key)
			check(state.purchase(head.id)=="已收入军械库","single "+key)
			check(not state.order_outfit143(key,preview.price).is_empty(),"old quote "+key)
			check(state.order_outfit143(key,int(coat.price)).is_empty(),"partial "+key)
			state.load_profile()
			check(state.profile.coins==9900-preview.price,"cost "+key)
			check(state.profile.equipped==preview.equipment,"reload "+key)
			var actual=state.player_stats()
			for item in [head,coat]:
				var tex=Art.equipment_texture(actual,item.slot)
				check(tex!=null and tex.get_size().y==(68 if item==head else 104),"texture "+item.id)
				check(actual[item.slot+"_art"]==item.id,"art "+item.id)
				check(is_equal_approx(actual[item.slot],item.stats[item.slot]),"value "+item.id)
			rows.append([key,preview.price,preview.required,Kits.numbers(actual),actual.helmet_vision])
			check(Kits.quote(state.items,state.profile,key).same,"owned "+key)
			check(not state.order_outfit143(key,0).is_empty(),"duplicate order "+key)
	state.profile=original
	state.save_profile()

func click(id:String):
	var button=main.screen.find_child(id,true,false)
	if not is_instance_valid(button) or button.disabled:
		failures.append("missing "+id)
		return
	var point=button.get_global_rect().get_center()
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=point
		root.push_input(e,true)
		await process_frame
	await create_timer(.32).timeout

func snap(id:String):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder+"/"+id+".png")==OK,id)

func visual():
	root.size=Vector2i(1280,720)
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	await create_timer(1.9).timeout
	var original=state.profile.duplicate(true)
	await click("OpenOutfit143")
	for i in Groups.size():
		await click("Group158_"+str(i+1))
		for key in Groups[i]:
			await click("Look143_"+key)
			check(main.shop_key143==key,"selection "+key)
			check(state.profile==original,"preview "+key)
			await snap(key)
	if not failures.is_empty():return
	check(main.screen.find_child("Order143",true,false).disabled,"locked order")
	await click("Trial143")
	var b=main.battle
	if not is_instance_valid(b):
		failures.append("trial")
		return
	b.autoplay=true
	check(b.practice and b.level.is_empty(),"practice")
	check(b.match_model.fighters[0].stats.armor_art=="coat_dawn158","trial gear")
	var start=Time.get_ticks_msec()
	while not main.result_visible and Time.get_ticks_msec()-start<90000:
		await process_frame
	check(main.result_visible and main.reward.coins==0,"trial reward")
	await snap("result")
	await create_timer(1.2).timeout
	b.exit_requested.emit()
	await create_timer(.4).timeout
	check(main.page=="outfit143" and main.shop_key143=="dawn","return")
	check(state.profile==original,"trial changed profile")
	await create_timer(1.5).timeout

func run():
	state=root.get_node("GameState")
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not args.has("--test-profile") or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/shop.json"
	state.backup_path=folder+"/backup.json"
	shop()
	if failures.is_empty() and DisplayServer.get_name()!="headless":await visual()
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"checks":count,"failures":failures},"  "))
	print("GEAR158 ",count," ",failures)
	if is_instance_valid(main):await main._shutdown_and_quit()
	quit(0 if failures.is_empty() else 1)
