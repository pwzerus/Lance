extends SceneTree
const Model=preload("res://scripts/core/joust_match.gd")
const DT=1.0/120.0
var failed=[]
var results={}
func check(ok,label):
	if not ok:failed.append(label)

func sweep(kg,length,raise_point,stub=false,side=0,h=DT):
	var stats={"lance_kg":kg,"reach":length,"lance_handling":1.0}
	var model=Model.new("arena",stats,stats,777)
	var f=model.fighters[side]
	f.lane_y=0.0
	f.aim=0.0
	f.broken=stub
	var goal=-.39 if raise_point else .39
	var arrive=10.0
	var first=.0
	var early=.0
	var effort=0.0
	for tick in range(roundi(1.25/h)):
		model.set_controls(side,goal,0.0,false,h,.43)
		if tick==0:first=absf(f.aim_rate)
		if tick==roundi(.1/h)-1:early=absf(f.aim)
		effort=maxf(effort,float(f.get("support152",0)))
		if absf(f.aim-goal)<.003:arrive=minf(arrive,(tick+1)*h)
		if absf(f.aim)>absf(goal)+.0005:
			failed.append("overshoot")
			break
	check(absf(f.aim-goal)<.0001,"settle")
	var fixed=float(f.aim)
	model.set_controls(side,-goal,0.0,false,0.0,1.0)
	check(f.aim==fixed,"paused")
	return [snappedf(first,.0001),snappedf(early,.0001),snappedf(arrive,.0001),snappedf(effort,.0001)]

func momentum152():
	var model=Model.new("arena",{}, {},79)
	model._ensure_body115(0)
	var rider=model.bodies115[0]
	var body=rider.body
	var hand=body.HAND_R
	var elbow=body.ELBOW_R
	var point=body.p[hand]
	var kick=Vector2(-800.0,91.0)
	var old_v=body.v
	var old_spin=body.omega
	var old_hand=body.vel[hand]
	var old_elbow=body.vel[elbow]
	var share=Model.Load152.share(model.fighters[0],0.)
	body.apply_impulse115("lance",point,kick,share)
	var hand_p=(body.vel[hand]-old_hand)/body.inv_mass[hand]
	var elbow_p=(body.vel[elbow]-old_elbow)/body.inv_mass[elbow]
	var chest_p=(body.v-old_v)*body.mass
	var torque=(body.omega-old_spin)*body.inertia+(body.p[elbow]-body.x).cross(elbow_p)+(point-body.x).cross(hand_p)
	var error=absf(torque-(point-body.x).cross(kick))
	var residual=(hand_p+elbow_p+chest_p-kick).length()
	check(error<.1 and residual<.01,"recoil impulse or angular momentum lost")
	check(elbow_p.length()>10 and chest_p.length()>10 and hand_p.length()>10,"isolated wrist")
	check(share>Model.Load152.share(model.fighters[0],-.60),"raised stock carried as level")
	results.reaction=[share,hand_p.length(),elbow_p.length(),chest_p.length(),residual,error]
	var peaks=[]
	for size in [4.0,16.0]:
		var f=model.fighters[0]
		Model.Load152.absorb(f,size,share)
		check(f.lance_compression==0.0,"instant stock motion")
		var peak=0.0
		for i in 160:
			Model.advance_reaction(f,DT)
			peak=maxf(peak,f.lance_compression)
		peaks.append(peak)
		check(f.lance_compression==0.0,"stock did not recover")
	check(peaks[0]>.1 and peaks[1]>peaks[0]*2,"same compression")
	results.compression=peaks

func reverse152():
	var model=Model.new("arena",{"lance_kg":7.0},{},123)
	var f=model.fighters[0]
	f.lane_y=0.0
	f.aim=0.0
	for tick in 11:model.set_controls(0,-.55,0.0,false,DT)
	var before=f.aim
	var duration=0
	for tick in 110:
		model.set_controls(0,.30,0.0,false,DT)
		if f.aim_rate<0:duration+=1
		if tick==0:check(f.aim<before,"instant reversal")
	check(duration>1 and duration<20 and absf(f.aim-.3)<.001,"could not redirect shaft")
	results.braking_ticks=duration
	model.set_controls(0,-.52,0.0,false,DT)
	model._reset_positions()
	check(f.aim_rate==0.0 and f.support152==0.0,"inherited arm drive")

# The historical 084 probe passes a 25-sample outline to the engine's
# triangulator. Replay its seeds against the actual indexed ribbon instead.
const Art152=preload("res://scripts/visual/lance_art.gd")
func strip152():
	var rng=RandomNumberGenerator.new()
	rng.seed=830011
	var smallest=INF
	for i in 500000:
		var length=rng.randf_range(150,330)
		var angle=rng.randf_range(-3.14,3.14)
		var hand=Vector2(rng.randf_range(-900,900),rng.randf_range(-900,900))
		var recoil=rng.randf_range(-1,1)
		var broken=i%4==0
		var stats={"lance_type":["standard","long","stout","light"][i%4],"lance_quality":i%6}
		var full=length
		if broken:length=66.
		var rear=i%3==0
		var start=-Art152.GRIP_BACK144 if i%3==1 else -Art152.BUTT145
		var end=-Art152.GRIP_BACK144 if rear else (length if broken else length-16.)
		var count=Art152.REAR_SAMPLES144 if rear else Art152.FRONT_SAMPLES144
		var triangles=Art152._rear_indices144 if rear else Art152._shaft_indices
		var upper=[]
		var lower=[]
		for j in count:
			var d=lerpf(start,end,float(j)/(count-1))
			var r=Art152.radius(stats,d,full)
			upper.append(Vector2(d,-r))
			lower.push_front(Vector2(d,r))
		var pts=Art152._mapped(upper+lower,hand,angle,length,broken,recoil)
		if triangles.size()!=6*(count-1):
			failed.append("missing strip indices")
			return
		for j in range(0,triangles.size(),3):
			var origin=pts[triangles[j]]
			var area=(pts[triangles[j+1]]-origin).cross(pts[triangles[j+2]]-origin)
			if not is_finite(area) or area<=0.0:
				failed.append(["reversed triangle",i,j,area])
				return
			smallest=minf(smallest,area*.5)
	results.ribbon=[500000,smallest]

func _initialize():
	if "--strip152" in OS.get_cmdline_user_args():strip152()
	for item in [["light",4.,247.],["heavy",7.,247.],["long",5.,283.],["standard",5.,247.],["stub",7.,247.]]:
		for lift in [true,false]:
			var key=item[0]+("_up" if lift else "_down")
			var run=sweep(item[1],item[2],lift,item[0]=="stub")
			results[key]=run
			check(run==sweep(item[1],item[2],lift,item[0]=="stub",1),"mirror "+key)
			check(absf(run[2]-sweep(item[1],item[2],lift,item[0]=="stub",0,1./60.)[2])<.03,"60Hz "+key)
	if "--baseline" not in OS.get_cmdline_user_args():
		momentum152()
		reverse152()
		check(results.light_up[1]>results.heavy_up[1]*1.2,"mass")
		check(results.standard_up[1]>results.long_up[1]*1.1,"length")
		check(results.heavy_down[1]>results.heavy_up[1]*1.12,"gravity")
		check(results.heavy_down[2]<results.heavy_up[2],"lift time")
		check(results.stub_up[1]>results.heavy_up[1],"fracture")
		check(results.heavy_up[3]>results.light_up[3],"support")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):FileAccess.open(arg.trim_prefix("--report="),FileAccess.WRITE).store_string(JSON.stringify({"results":results,"failures":failed,"passed":failed.is_empty()}))
	print("LOAD152 ",results," ",failed)
	quit(0 if failed.is_empty() else 1)
