extends SceneTree
## Isolated renderer only. Use the same capture grid and frame ordering for
## source builds and installed candidates. Hash uncompressed RGBA bytes.
const Catalogue=preload("res://scripts/core/catalogue.gd")
var folder:=""
var failures=[]

class Sheet extends Node2D:
	const Shield=preload("res://scripts/visual/shield_art.gd")
	var shields=[]
	var facing:=1
	var recoil:=0.0
	var projected:=true
	var draw_us=[]
	var hot=false

	func _draw()->void:
		var start=Time.get_ticks_usec()
		for i in range(shields.size()):
			var point=Vector2(70+(i%9)*140,92+floori(i/9.0)*182)
			var condition=[1.0,.72,.28][i%3]
			if hot:
				point=Vector2(80+(i%8)*138,100+floori(i/8.0)*175)
				condition=.35
			var stats=shields[i]
			if projected:
				draw_set_transform(point,.16*facing,Vector2(facing,1))
				Shield.draw(self,stats,Vector2.ZERO,true,Color.WHITE,recoil,1.0,facing,condition)
			else:
				Shield.draw(self,stats,point,false,Color.WHITE,recoil,.85,facing,condition)
		draw_set_transform(Vector2.ZERO,0)
		draw_us.append(Time.get_ticks_usec()-start)

func _initialize():
	call_deferred("run")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	RenderingServer.set_default_clear_color(Color("21382f"))
	root.size=Vector2i(1260,546)
	root.content_scale_size=root.size
	var sheet=Sheet.new()
	var gear=state.default_profile().equipped.duplicate(true)
	for item in state.items:
		if item.slot!="shield":continue
		gear.shield=item.id
		sheet.shields.append(Catalogue.stats(state.items,gear))
	if sheet.shields.size()!=27:failures.append("shield count")
	root.add_child(sheet)
	var hashes={}
	for projected in [false,true]:
		for facing in [-1,1]:
			for recoil in [0.0,.45,1.0]:
				sheet.projected=projected
				sheet.facing=facing
				sheet.recoil=recoil
				sheet.queue_redraw()
				await RenderingServer.frame_post_draw
				var frame=root.get_texture().get_image()
				var name="%d-%d-%02d"%[int(projected),facing,int(recoil*100)]
				if frame.save_png(folder+"/"+name+".png")!=OK:failures.append(name)
				var ctx=HashingContext.new()
				ctx.start(HashingContext.HASH_SHA256)
				ctx.update(frame.get_data())
				hashes[name]=ctx.finish().hex_encode()
				await process_frame
	var plates=sheet.shields.filter(func(stats):return stats.get("shield_class","")=="heavy" and stats.get("shield_line_tier",0)==3)
	if plates.is_empty():
		failures.append("no heavy shields")
	else:
		sheet.hot=true
		sheet.shields=[]
		for i in range(24):sheet.shields.append(plates[i%plates.size()])
		sheet.draw_us.clear()
		for i in range(96):
			sheet.facing=1 if i%2==0 else -1
			sheet.recoil=sin(i*.06)*.5+.5
			sheet.queue_redraw()
			await RenderingServer.frame_post_draw
			await process_frame
	if sheet.draw_us.size()<96:failures.append("missing redraws")
	sheet.draw_us.sort()
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"hashes":hashes,
		"per_shield_us":sheet.draw_us[sheet.draw_us.size()/2]/24.0 if not sheet.draw_us.is_empty() else 0.0}))
	file.close()
	sheet.free()
	quit(0 if failures.is_empty() else 1)
