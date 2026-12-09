extends RefCounted
var bins:Dictionary={}
var samples:=0
var cursor:=Vector2(800,350)
var next_move:=0
var mounted_id:=0
var bout:=0
var horse:=""
var loadout:=""

func equip(state,kit:String,index:int)->void:
	horse="horse_steady" if index%2==0 else "horse_courser"
	loadout=kit
	bout=index
	if horse not in state.profile.owned:state.profile.owned.append(horse)
	state.profile.equipped.horse=horse

func observe(b,root)->void:
	if not b.presentation_ready:return
	b.autoplay=false
	var m=b.match_model
	var f:Dictionary=m.fighters[0]
	if m.phase!="charge" or f.unseated:return
	if mounted_id!=b.get_instance_id():
		mounted_id=b.get_instance_id()
		cursor=Vector2(820,360)
		var button:=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.position=cursor
		button.pressed=true
		root.push_input(button,true)
	var pose:Dictionary=b.Model.gait_pose(f)
	var key:="%s/%s/%d"%[loadout,horse,floori(float(f.speed)/50.0)*50]
	var band:Dictionary=bins.get(key,{"n":0,"min":INF,"max":-INF,"sum":0.0,"sum2":0.0,"saddle_lag2":0.0,"armor_kg":f.stats.get("armor_kg",0),"stability":f.stats.get("stability",1)})
	var y:float=pose.offset.y
	band.n+=1
	band.min=minf(band.min,y)
	band.max=maxf(band.max,y)
	band.sum+=y
	band.sum2+=y*y
	band.saddle_lag2+=pow(float(pose.rider_offset.y),2)
	bins[key]=band
	if Time.get_ticks_msec()<next_move:return
	next_move=Time.get_ticks_msec()+125
	var opponent:Dictionary=m.fighters[1]
	var zones=[b.Model.body_position(opponent),b.Model.flank_position(opponent),b.Model.head_position(opponent)]
	var target:Vector2=zones[(bout+m.pass_number)%3]
	var change:float=clampf(target.y-(b.pointer_height120 if b.pointer_height_valid120 else b.Model.tip_position(f).y),-22,22)
	cursor.y=clampf(cursor.y+change*b.camera.zoom.y,162,714)
	var motion:=InputEventMouseMotion.new()
	motion.position=cursor
	root.push_input(motion,true)
	samples+=1
