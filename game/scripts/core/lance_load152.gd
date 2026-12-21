extends RefCounted
## Pitch about the upper-arm rest. Normalized game units, positive down.
## Keep motor and gravity in lane-neutral coordinates. The shaft's angular
## inertia scales as mL², its gravitational moment as mL. The hand and
## braced upper arm retain inertia after the front section snaps.
const STEP=1.0/120.0
const REST=.48
const REFERENCE=247.0

static func pitch(f:Dictionary,angle:float,target:float,cap:float,dt:float)->Vector2:
	var length=maxf(66.0,float(f.stats.get("reach",REFERENCE)))
	var fraction=66.0/length if f.broken else 1.0
	var span=length*fraction/REFERENCE
	var mass=clampf(float(f.stats.get("lance_kg",5.0)),1.0,12.0)*fraction/5.0
	var moment=mass*span
	var inertia=.42+.58*moment*span
	var rate=float(f.get("aim_rate",0.0))
	var power=maxf(.5,cap*13.0)
	var remaining=minf(dt,.25)
	var work=0.0
	while remaining>.000001:
		var h=minf(remaining,STEP)
		var error=target-angle
		# Gravity spends part of the available torque on holding level.
		# The rider actively balances it at rest, so the reticle never drifts.
		var gravity=moment*maxf(0.0,cos(angle))*.23
		var lift=power*maxf(.45,1.0-gravity)/inertia
		var lower=power*(1.0+gravity)/inertia
		var brake=lower if error<0 else lift
		var limit=cap*clampf(1.0/sqrt(inertia),.78,1.08)
		if error<0:limit*=1.0-minf(.16,gravity*.42)
		# Begin braking before reaching the requested line. A reversal
		# must dissipate the old angular momentum before it changes sign.
		# Account for this step's travel before reserving braking distance.
		var half=brake*h*.5
		var room=maxf(0.0,absf(error)-maxf(0.0,rate*signf(error))*h*.5)
		var stop=(sqrt(2.0*brake*room+half*half)-half)*.93
		var want=signf(error)*minf(limit,minf(stop,absf(error)*17.0))
		var next=move_toward(rate,want,h*(lift if want<rate else lower))
		work+=(rate-next)*inertia
		var travel=(rate+next)*.5*h
		if absf(error)<.00005 and absf(next)<.012:
			angle=target
			next=0.0
		elif absf(travel)>=absf(error) and travel*error>0 and absf(next)<brake*h*1.5:
			angle=target
			next=0.0
		else:
			angle+=travel
		if angle<-.68 or angle>.58:
			angle=clampf(angle,-.68,.58)
			next=0.0
		rate=next
		remaining-=h
	# Arm effort includes the portion of the lifting torque used to
	# oppose the weight while accelerating. At rest the stock is seated.
	var effort=work/(power*maxf(.000001,dt))
	var torque=clampf(effort*sqrt(moment),-1.0,1.0)
	var response=1.0-exp(-22.0*dt)
	f.support152=lerpf(float(f.get("support152",0.0)),torque,response)
	return Vector2(angle,rate)

# Fraction of the axial reaction taken at the upper arm. The wrist
# controls the remainder. A tired rider with a raised lance braces less.
static func share(f:Dictionary,elevation:float)->float:
	var line=1.0-smoothstep(.08,.64,absf(elevation))
	var reserve=clampf(float(f.get("arm",100.0))*.01,0.0,1.0)
	return .24+.44*line*lerpf(.48,1.0,reserve)

# Compression of the stock against the sleeve, in local pixels. It
# changes the arm target without applying the same impulse a second time.
static func absorb(f:Dictionary,reaction:float,share_arm:float)->void:
	var kg=maxf(1.,float(f.stats.get("lance_kg",5.0)))
	f.lance_compression_velocity=minf(415.,float(f.lance_compression_velocity)+
		reaction*share_arm*36.0*sqrt(7.0/(kg+2.0)))

static func relax(f:Dictionary,h:float)->void:
	var d=float(f.lance_compression)
	var speed=float(f.lance_compression_velocity)
	if speed==0 and d==0:return
	speed-=h*(360.0*d+28.0*speed)
	d+=speed*h
	if d<=0.0 or (d<.003 and absf(speed)<.08):
		d=0.0
		speed=0.0
	elif d>=12.0:
		d=12.0
		speed=minf(speed,0.0)
	f.lance_compression=d
	f.lance_compression_velocity=speed
