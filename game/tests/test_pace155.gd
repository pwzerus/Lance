extends SceneTree
## Real 3-pass travel, opposing pace fixed. Suppress hits only here, to stop
## early victories from biasing the third pass. Live contacts in play153.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
var failures=[]
var items=[]
var path=""
var picture=false
var rows=[]

func _initialize():call_deferred("run")

# Skip the rider solver in the contact-free matrix only. The rendered
# three-pass control runs the full model to cross-check both outputs.
class Travel extends "res://scripts/core/joust_match.gd":
	func _advance_pair123(_delta:float)->bool:return true
	func _ensure_body115(_index:int)->void:pass
	func _cache_pose(_fighter:Dictionary)->void:pass

func series(id:String,tier:int,policy:String):
	var equipment={"horse":id,"armor":"eng_armor_"+str(tier),"helmet":"eng_helmet_"+str(tier),"shield":"eng_shield_"+str(tier),"caparison":"caparison_wool","lance":"lance_ash"}
	var stats=Catalogue.stats(items,equipment)
	equipment.horse="horse_bay"
	var engine=Model if picture else Travel
	var model=engine.new("arena",stats,Catalogue.stats(items,equipment),155001)
	var dt=1.0/60
	var n=0
	var elapsed=0.0
	var approach=[]
	var old_stride=0.0
	for tick in 4200:
		if n!=model.pass_number:n=model.pass_number;elapsed=0.0
		var gap=model.fighters[1].x-model.fighters[0].x
		var f:Dictionary=model.fighters[0]
		if model.phase=="charge":
			if elapsed==0.0 and f.stride156!=0.0:failures.append("stride carry")
			if gap<330 and approach.size()<n:
				approach.append([elapsed,f.speed,f.stamina,f.stride156,model.fighters[1].speed])
		var rush=policy=="held" or (gap>0 and (gap<1600 or (policy=="split" and elapsed<1.35)))
		for i in 2:
			model.set_controls(i,-.08,0.0,rush if i==0 else (gap<1950 and gap>0),dt,.5)
			model.fighters[i].acted=true
		if model.phase=="charge":elapsed+=dt
		old_stride=f.stride156
		model.step(dt)
		if model.phase=="charge" and absf(f.stride156-old_stride)>.61*dt:failures.append("stride jump")
		model.drain_events()
		if model.phase=="ended":break
	if model.result.get("pace155",[]).size()!=2:failures.append("missing");return
	var tracks=model.result.pace155
	for track in tracks:
		if track.size()!=3:failures.append("short")
		for j in track.size():
			var r=track[j]
			if r.point!="交错" or r.number!=j+1 or absf(r.start-r.spent+r.recovered-r.finish)>.001 or r.low<0 or r.peak<=0 or r.finish>100:failures.append("accounting")
			if j and absf(track[j-1].finish+r.rest-r.start)>.001:failures.append("rest")
	rows.append({"horse":id,"tier":tier,"policy":policy,"tracks":tracks,"approach":approach})

func run():
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	picture="--picture" in args
	if path=="" or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND")=="" or not "--test-profile" in args:quit(2);return
	items=Catalogue.load_items()
	for item in items:
		if item.slot!="horse":continue
		if not "--all" in args and item.id not in ["horse_courser","horse_bay","horse_cob"]:continue
		if picture and item.id!="horse_courser":continue
		for tier in [5] if picture else [0,5]:
			for policy in ["split"] if picture else ["held","split","late"]:
				series(item.id,tier,policy)
		print("PACE155 ",item.id," ",rows.size())
	if rows.is_empty():failures.append("no rows")
	if not picture and failures.is_empty():
		var wins=0
		var costs=0
		for j in range(1,rows.size(),3):
			var split=rows[j].approach
			var late=rows[j+1].approach
			if split.size()!=3 or late.size()!=3:
				failures.append("incomplete approach")
				continue
			if split[0][0]>=late[0][0]:failures.append("no initiative "+str(rows[j].horse))
			if split[0][1]>late[0][1]:wins+=1
			if split[2][2]<late[2][2]-5.0:costs+=1
		if wins*6<=rows.size() or costs==0:failures.append("lost pacing tradeoff")
	if picture and failures.is_empty():await inspect_screen()
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures}))
	print("PACE155 DONE ",rows.size()," ",failures)
	quit(0 if failures.is_empty() else 1)

func inspect_screen():
	if DisplayServer.get_name()=="headless":failures.append("no display");return
	root.size=Vector2i(1280,720)
	var view=preload("res://scripts/ui/contact_review120.gd").new()
	view.pace155=rows[0].tracks
	root.add_child(view)
	await process_frame
	view.toggle155.pressed.emit()
	await process_frame
	await RenderingServer.frame_post_draw
	if not view.pace_panel155.visible or view.cards[0].visible:failures.append("page")
	if root.get_texture().get_image().save_png(path+".png")!=OK:failures.append("image")
	view.toggle155.pressed.emit()
	if view.pace_panel155.visible or not view.cards[0].visible:failures.append("back")
	view.queue_free()
	await process_frame
