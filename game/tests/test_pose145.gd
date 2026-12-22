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
var ink_checks=0
var crowded=0
var overlaps=0
var min_space=INF
var exposed147=0
var equipment147=false
var movie147=false
var counter147=false
var loadout147={}
var loadouts147=[]
var chains147=[]
var minimum_lane148=INF
var moving_checks148=0
var stock_error152=0.0
var tip_error152=0.0
var min_lead149=INF
var min_handle151=INF
var shaft_cells149=0
var covered149=0
var seams151=0
var open151=0
var sleeve_front150=0
var rim_occlusions150=0
var wood_pixels149=0
func check_motion148(actor,pose,inv,label,tick):
	var guard=Rider._arm_in_space(pose.left,inv)
	var weapon=Rider._arm_in_space(pose.right,inv)
	actor._tailor_arm140("left",guard,inv)
	actor._tailor_arm140("right",weapon,inv)
	var face=inv*actor.visible_shield148(pose,guard)
	var stats=actor.fighter.stats
	var facing=actor.fighter.direction
	# Measure the handle in the actual rotated shield, not along the
	# horizontal axis. A side grip must fail even if the arms are apart.
	var outline=Model.Shield.polygon(stats.shield_shape,stats.shield_scale)
	# The swept point and the actual rendered rim must use the same
	# turn around the strap, for either direction and any guard height.
	var f=actor.fighter
	var plane=Model.shield_transform(f)
	var hit=plane*outline[0]
	var expected=hit+Rider.guard_offset148(f)+Rider.cue_delta155(f,hit)
	if (inv*expected).distance_to(face*outline[0])>.05 and failed.size()<8:
		failed.append(["rim drift",label,tick,facing])
	var handle=face.affine_inverse()*guard.palm140
	var margin=INF
	for i in outline.size():
		margin=minf(margin,Geometry2D.get_closest_point_to_segment(handle,outline[i-1],outline[i]).distance_to(handle))
	min_handle151=minf(min_handle151,margin)
	if (not Geometry2D.is_point_in_polygon(handle,outline) or margin<8.0) and failed.size()<6:
		failed.append(["grip on rim",label,tick,facing,margin])
	var tip=weapon.weapon_base145+weapon.shaft140*weapon.weapon_length145
	# The sleeve must actually meet the wood, and the weight response
	# must not draw a different point from the swept contact model.
	var rest=Vector2(weapon.shoulder).lerp(weapon.elbow,Model.Load152.REST)
	var rear=weapon.weapon_base145-weapon.shaft140*weapon.pocket_depth148
	var off=rest.distance_to(Geometry2D.get_closest_point_to_segment(rest,rear,weapon.palm140))
	var tip_error=tip.distance_to(inv*Model.tip_position(actor.fighter))
	stock_error152=maxf(stock_error152,off)
	tip_error152=maxf(tip_error152,tip_error)
	if (off>.01 or tip_error>.01) and failed.size()<8:
		failed.append(["stock or tip drift",label,tick,facing,off,tip_error])
	var lane=INF
	var lead=face.origin.x*facing
	for i in outline.size():
		var pair=Geometry2D.get_closest_points_between_segments(weapon.palm140,tip,face*outline[i-1],face*outline[i])
		lane=minf(lane,pair[0].distance_to(pair[1]))
	min_lead149=minf(min_lead149,lead)
	if (lane<6.0 or lead<6.0) and failed.size()<8:
		failed.append(["guard projection",label,tick,facing,lane,lead])
	minimum_lane148=minf(minimum_lane148,lane)
	moving_checks148+=1
# Chest, visor, shield and lance come from the player catalogue.
const KITS158={
	"courier":["eng",-1,0,"light",0],
	"dyer":["fr",-1,5,"stout",2],
	"scout":["de",-1,3,"long",1],
	"scale":["it",-1,0,"light",2],
	"falcon":["fr",-1,1,"long",4],
	"dawn":["de",-1,5,"stout",5]
}
const KITS147={
	"eng":["eng",2,0,"light",0],
	"black":["de",5,5,"stout",5],
	"silver":["it",4,3,"long",4],
	"gold":["fr",5,1,"light",5],
	"fluted":["de",4,3,"long",2],
	"cloth":["eng",-1,5,"stout",4]
}

# Draw the real sleeves, gloves and armour separately in the same coordinates.
# Separate passes include the visible shaft, guard, rim and full shield.
# Each side is clipped to a single cell so a long lance cannot leak next door.
class ArmMask extends Rider:
	var mask_side="right"
	var leg_pose151={}
	func _draw():
		cloth_id139=str(fighter.stats.get("armor_art",""))
		cloth_colors139=Common.CLOTH.get(cloth_id139,[])
		if mask_side in ["near","far"]:
			var leg=leg_pose151[mask_side]
			stirrup_alpha=0.0 # Leather cannot conceal a missing knee.
			var leg_mirror=Vector2(fighter.direction,1)
			draw_set_transform(Vector2(0,-103)-leg.hip*leg_mirror,0,leg_mirror)
			_draw_seated_leg(leg,Color.WHITE,mask_side=="near")
			return
		var pose=arm_pose(fighter)
		var inverse=pose.torso_transform.affine_inverse()
		var side="right" if mask_side in ["right","loaded","equipped"] else "left"
		var arm=_arm_in_space(pose[side],inverse)
		_tailor_arm140(side,arm,inverse)
		var mirror=Vector2(fighter.direction,1)
		if mask_side=="equipped":
			var guard=_arm_in_space(pose.left,inverse)
			_tailor_arm140("left",guard,inverse)
			draw_equipped150(arm,Transform2D.IDENTITY,arm.weapon_base145*mirror,(arm.shaft140*mirror).angle(),arm.weapon_length145,inverse*visible_shield148(pose,guard),"bend")
		elif side=="right":
			draw_weapon149(arm,Transform2D.IDENTITY,arm.weapon_base145*mirror,(arm.shaft140*mirror).angle(),arm.weapon_length145,mask_side=="loaded")
		elif mask_side=="shield":
			draw_set_transform_matrix(inverse*visible_shield148(pose,arm))
			_draw_shield(Vector2.ZERO,"bend")
		else:
			_draw_anatomical_arm(side,arm,Color.WHITE,true,true)
			_draw_grip(side,arm,Color.WHITE)

# Test the raster centreline on each limb separately. The body, lance,
# shield and horse cannot fill a hole in one of these passes.
func seam151(im:Image,origin:Vector2i,chain:Array,background:Color,context:Array):
	seams151+=1
	for j in range(1,chain.size()):
		var a:Vector2=chain[j-1]
		var b:Vector2=chain[j]
		var n=ceili(a.distance_to(b))
		for i in range(1,n+1):
			var offset=Vector2i(a.lerp(b,float(i)/n).floor())
			var point=origin+offset
			if not Rect2i(Vector2i.ZERO,im.get_size()).has_point(point) or im.get_pixelv(point)==background:
				open151+=1
				if open151<=4:failed.append(["limb seam",context,j,i,n,str(offset)])
				return

func ink_trial146():
	var state=root.get_node("GameState")
	var shirts=["tunic_linen139","tunic_wool139","tunic_quilt139","tunic_leather139","mail_basic"]
	for region in ["eng","de","fr","it"]:
		for tier in 6:shirts.append("%s_armor_%d"%[region,tier])
	for label in KITS158:shirts.append("coat_"+label+"158")
	for shirt in shirts:
		var gear=state.default_profile().equipped
		gear.armor=shirt
		gear.shield="de_shield_5"
		gear.lance="de_lance_stout_5"
		var stats=Catalogue.stats(state.items,gear)
		var model=Model.new("arena",stats,stats,146)
		var actors=[]
		for cell in 16:
			var i=cell%8
			var f=model.fighters[cell/8].duplicate()
			f.x=0.0
			f.lane_y=0.0
			f.guard=[0.,.15,.34,.43,.55,.7,.85,1.][i]
			f.aim=[.26,-.08,.15,-.08,-.24,.06,.24,-.38][i]
			f.lean=[.5,0.,.45,0.,-.7,.0,.28,-.6][i]
			var actor=ArmMask.new()
			var pane=Control.new()
			pane.clip_contents=true
			pane.position=Vector2(cell%4,cell/4)*180
			pane.size=Vector2.ONE*180
			root.add_child(pane)
			actor.position=Vector2(88,139)
			actor.fighter=f
			var mount=f.duplicate()
			mount.gait_moving=true
			mount.gait_phase=i*TAU/8.0
			mount.speed=[110.0,210.0,340.0,480.0][i%4]
			actor.leg_pose151=Rider.seated_leg_pose(mount)
			pane.add_child(actor)
			actor.set_process(false)
			actors.append(actor)
		var masks=[]
		for side in ["right","left","loaded","shield","equipped","near","far"]:
			for actor in actors:
				actor.mask_side=side
				actor.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			masks.append(im)
			if shirt in ["tunic_linen139","mail_basic"]:im.save_png(folder+"/"+shirt+"_"+side+".png")
		for cell in 16:
			var start=Vector2i(cell%4,cell/4)*180
			var rear=-INF
			var front=INF
			var bg=masks[0].get_pixel(88,2)
			var count=0
			var wood=0
			var crossed=0
			for y in range(start.y,start.y+180):
				for x in range(start.x,start.x+180):
					var at=(x-start.x-88)*actors[cell].fighter.direction
					var a=masks[0].get_pixel(x,y)!=bg
					var b=masks[1].get_pixel(x,y)!=bg
					# A closed fist behind the shield now sits beneath its boss.
					# Keep the raw overlap check, and measure the exposed sleeves.
					if b and masks[3].get_pixel(x,y)==bg:rear=maxf(rear,at)
					if a and masks[3].get_pixel(x,y)==bg:front=minf(front,at)
					if a and b:count+=1
					if masks[2].get_pixel(x,y)!=masks[0].get_pixel(x,y):
						wood+=1
						if masks[3].get_pixel(x,y)!=bg:
							# Compare the actual composite to a clean shield. A rear
							# end hidden behind the rim must leave the device intact.
							rim_occlusions150+=1
							if masks[4].get_pixel(x,y)!=masks[3].get_pixel(x,y):crossed+=1
						elif b:crossed+=1
			# Keep the shield covering the sternum AND the leading side at
			# mid guard. Moving it behind the body would pass clearance alone.
			if cell%8 in [3,4]:
				var dir=actors[cell].fighter.direction
				var sternum=start+Vector2i(88,89)
				if masks[3].get_pixelv(sternum)==bg or masks[3].get_pixelv(sternum+Vector2i(dir*19,0))==bg:
					if failed.size()<6:failed.append(["uncovered chest",shirt,cell])
				else:covered149+=1
			# Compare the loaded and bare sleeve at the crossing, not just
			# the space between left and right. The fist itself stays over wood.
			var f=actors[cell].fighter
			var pose=Rider.arm_pose(f)
			var inv=pose.torso_transform.affine_inverse()
			var arm=Rider._arm_in_space(pose.right,inv)
			actors[cell]._tailor_arm140("right",arm,inv)
			var left=Rider._arm_in_space(pose.left,inv)
			actors[cell]._tailor_arm140("left",left,inv)
			var origin=start+Vector2i(88,139)
			seam151(masks[0],origin,[arm.shoulder,arm.elbow,arm.wrist140,arm.palm140],bg,[shirt,cell,"right"])
			seam151(masks[1],origin,[left.shoulder,left.elbow,left.wrist140,left.palm140],bg,[shirt,cell,"left"])
			var legs=actors[cell].leg_pose151
			var mirror=Vector2(f.direction,1)
			for layer in 2:
				var leg=legs[["near","far"][layer]]
				# The hip is overlapped by the coat. Check the exposed
				# thigh down to the ankle through the whole knee and cuff.
				seam151(masks[5+layer],start+Vector2i(88,36),[(leg.knee-leg.hip)*.48*mirror,(leg.knee-leg.hip)*mirror,(leg.ankle-leg.hip)*mirror],bg,[shirt,cell,layer])
			var pocket=Vector2(arm.shoulder).lerp(arm.elbow,.48)
			var grip=start+Vector2i(88,139)+Vector2i(Vector2(arm.palm140).floor())
			if masks[4].get_pixelv(grip)==bg or masks[4].get_pixelv(grip)!=masks[0].get_pixelv(grip):
				if failed.size()<6:failed.append(["covered hand",shirt,cell])
			var visible=0
			for step in range(-4,5):
				var pixel=start+Vector2i(88,139)+Vector2i((pocket+arm.shaft140*step).floor())
				var bare=masks[0].get_pixelv(pixel)
				if bare!=bg and masks[2].get_pixelv(pixel)!=bare:visible+=1
			if visible<6:
				if failed.size()<6:failed.append(["lance behind upper arm",shirt,cell,visible])
			else:sleeve_front150+=1
			wood_pixels149+=wood
			if crossed>0 or wood==0:
				shaft_cells149+=1
				if shaft_cells149<6:failed.append(["visible shaft",shirt,cell,wood,crossed])
			# Check the central opening in the chest artwork, including
			# the outer half that the old shoulder seal failed to reach.
			if not Rider.Common.CLOTH.has(shirt):
				for layer in 2:
					var offset=32 if layer==0 else -36
					var centre=start+Vector2i(88+offset*actors[cell].fighter.direction,74)
					for dy in range(-9,10):
						for dx in range(-6,7):
							if dx*dx+dy*dy*.44<=36 and masks[layer].get_pixelv(centre+Vector2i(dx,dy))==bg:
								exposed147+=1
			if not is_finite(rear+front):failed.append(["empty mask",shirt,cell])
			min_space=minf(min_space,front-rear-1)
			if count>0:overlaps+=1
			if front-rear-1<3:
				crowded+=1
				if crowded<5:failed.append(["guard versus grip",shirt,cell,front,rear])
			ink_checks+=1
		for actor in actors:actor.get_parent().queue_free()
		await process_frame
	print("ARM_INK146 ",ink_checks," overlap ",overlaps," crowded ",crowded," gap ",min_space)
	if sleeve_front150!=ink_checks:failed.append(["front layer",sleeve_front150,ink_checks])
	if covered149!=shirts.size()*4:failed.append(["chest coverage",covered149])
	if exposed147:failed.append(["open socket",exposed147])
	if crowded>0 or overlaps>0:failed.append(["sleeve clearance",crowded,overlaps,min_space])


func _initialize():call_deferred("run")

func strip(label:String, ticks:Array, falling:bool, armor:bool):
	var sheet=Image.create(1440,720,false,Image.FORMAT_RGBA8)
	var state=root.get_node("GameState")
	var gear=state.default_profile().equipped
	if armor:
		gear.armor="eng_armor_2"
		gear.helmet="eng_helmet_2"
	if equipment147:
		for key in loadout147:gear[key]=loadout147[key]
	var stats=Catalogue.stats(state.items,gear)
	if equipment147:
		if float(stats.shield_scale)!=float(1.18 if loadout147.shield.right(1)!="0" else .85) or stats.lance_type!=loadout147.lance.split("_")[2]:failed.append(["catalogue",label])
		loadouts147.append([label,stats.armor_art,stats.shield_shape,stats.shield_scale,stats.lance_type,stats.reach])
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
	var stills=ticks.duplicate()
	if movie147:
		for frame in range(0,stills[-1]+1,5):
			if frame not in ticks:ticks.append(frame)
		ticks.sort()
	for stop in ticks:
		while tick<stop:
			tick+=1
			if falling:
				for row in rows:row[1].advance(1.0/120)
			else:
				for i in 2:
					var raised=tick<130
					var lean=-.65 if raised!=counter147 else .5
					model.set_controls(i,-.38 if raised else .27,lean,false,1.0/120,1.0 if raised else .0)
				model.step(1.0/120)
				if equipment147:
					for row in rows:
						var current=Rider.arm_pose(row[1].fighter)
						check_motion148(row[1],current,current.torso_transform.affine_inverse(),label,tick)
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
				if equipment147:
					var pose=Rider.arm_pose(f)
					var inv=pose.torso_transform.affine_inverse()
					for side in ["left","right"]:
						var arm=Rider._arm_in_space(pose[side],inv)
						row[1]._tailor_arm140(side,arm,inv)
						var vec=Vector2(f.direction,1)
						var a=Vector2(arm.shoulder)*vec
						var b=Vector2(arm.elbow)*vec
						var c=Vector2(arm.palm140)*vec
						var degree=absf(rad_to_deg((a-b).angle_to(c-b)))
						chains147.append([label,tick,i,side,a.x,a.y,b.x,b.y,c.x,c.y,b.distance_to(c),degree])
						if b.distance_to(c)<15 or degree<24:failed.append(["pinch",label,tick,side])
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
		if movie147 and tick%5==0:
			var clip=image.get_region(Rect2i(0,0,360,720))
			if clip.save_png(folder+"/%s_%03d.png"%[label,int(tick/5)])!=OK:failed.append("clip")
		if tick in stills:
			sheet.blit_rect(image,Rect2i(0,0,360,720),Vector2i(col*360,0))
			col+=1
	if sheet.save_png(folder+"/"+label+".png")!=OK:failed.append(label)
	sheets.append(label)
	for row in rows:row[2].queue_free()
	await process_frame

func run():
	for arg in OS.get_cmdline_user_args():
		if arg=="--kits147":equipment147=true
		if arg=="--movie147":movie147=true
		if arg=="--counter147":counter147=true
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or not root.get_node("GameState").save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(720,720)
	root.content_scale_size=Vector2i(720,720)
	RenderingServer.set_default_clear_color(Color("435253"))
	await process_frame
	if equipment147:
		var kits=KITS158 if OS.get_cmdline_user_args().has("--wardrobe158") else KITS147
		for label in kits:
			var k=kits[label]
			loadout147={"shield":"%s_shield_%d"%[k[0],k[2]],"lance":"%s_lance_%s_%d"%[k[0],k[3],k[4]]}
			if k[1]>=0:
				loadout147.armor="%s_armor_%d"%[k[0],k[1]]
				loadout147.helmet="%s_helmet_%d"%[k[0],k[1]]
			if label in KITS158:
				loadout147.armor="coat_"+label+"158"
				loadout147.helmet="hat_"+label+"158"
				if OS.get_cmdline_user_args().has("--mix158"):
					# Heavy visor over cloth and open civilian cap on plate.
					var opposite=kits.keys()[kits.size()-1-kits.keys().find(label)]
					loadout147.helmet="hat_"+opposite+"158"
			await strip(label,[42,111,173,260],false,false)
			await strip(label+"_fall",[8,23,43,155],true,false)
	else:
		await ink_trial146()
		await strip("raise",[0,21,53,115],false,false)
		await strip("lower",[130,163,197,260],false,false)
		await strip("armor",[42,111,173,260],false,true)
		await strip("plate",[0,113,169,259],false,true)
		await strip("release",[0,12,23,40],true,false)
		await strip("land",[35,65,107,240],true,true)
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"stock_error152":stock_error152,"tip_error152":tip_error152,"seam_checks":seams151,"open_seams":open151,"min_handle":min_handle151 if moving_checks148 else null,"rim_pixels":rim_occlusions150,"front_layer":sleeve_front150,"covered":covered149,"shaft_cells":shaft_cells149,"wood_pixels":wood_pixels149,"min_lead":min_lead149 if moving_checks148 else null,"exposed":exposed147,"motion_checks":moving_checks148,"minimum_lane":minimum_lane148 if moving_checks148 else null,"chains":chains147,"loadouts":loadouts147,"passed":failed.is_empty(),"failures":failed,"sheets":sheets,"samples":samples,"ink_checks":ink_checks,"overlaps":overlaps,"crowded":crowded,"min_space":min_space if ink_checks else null}))
	print("POSE145 ",sheets," ",failed)
	quit(0 if failed.is_empty() else 1)
