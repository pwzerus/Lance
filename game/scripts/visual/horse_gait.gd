extends RefCounted
## Authored walk/trot/canter/transverse-gallop curves. All timing is deterministic.
## Legs: far hind, near hind, far fore, near fore. Speeds are game units.
const WALK_TOUCHDOWN = [0.0,.5,.25,.75]
const TROT_TOUCHDOWN = [0.0,.5,.5,1.0]
const CANTER_TOUCHDOWN = [0.0,.28,.28,.58]
const GALLOP_TOUCHDOWN = [0.0,.14,.39,.53]
const HIP_POINTS = [Vector2(-86,-150),Vector2(-99,-148),Vector2(59,-136),Vector2(72,-134)]
const REST_FEET = [Vector2(-106,12),Vector2(-119,12),Vector2(52,12),Vector2(65,12)]
const GROUND = 12.0
# One measured whole-horse rest pose, in saddle/ground game coordinates.
# Legacy names map shoulder/elbow/carpus/fetlock to hip/proximal/knee/ankle
# in front, and hip/stifle/hock/fetlock behind. The carpus is NOT a stifle.
const FORE_PROXIMAL = Vector2(-19,37)
const HIND_PROXIMAL = Vector2(13,44)
const FORE_RADIUS = Vector2(1,45)
const FORE_CANNON = Vector2(-1,41)
const HIND_TIBIA = Vector2(-48,46)
const HIND_CANNON = Vector2(2,44)
const PASTERN = Vector2(12,23)
const HIND_PASTERN = Vector2(13,26)
# ART-063: the old rigid fetlock-to-sole vector is split at the coronet into
# a pastern bone and a rigid hoof capsule (v050 plate coronet/sole landmarks,
# 180/666 game units per px). The sum is unchanged, so the rest pose is too.
# Under load the fetlock sinks while the hoof stays flat on the ground.
const FORE_HOOF = Vector2(5.41,11.89)
const HIND_HOOF = Vector2(3.24,12.43)
# Peak fetlock extension under load per gait, radians (walk/trot/canter/gallop).
# A gallop stance lasts ~.1s. With the sin^2 load curve, .30 peaks near
# 10 rad/s, under the 12 rad/s toe bound (art063-anatomy01 measured ~14 rad/s
# for the first smoothstep(sin) curve with a .32 peak).
const FETLOCK_SINK = [.10,.20,.26,.30]
# Retain legacy reach bounds for callers; exact bone-length checks must use
# segment_lengths(front), because a fore cannon is shorter than a hind one.
const UPPER = 66.48308055437865
const LOWER = 44.04543109109048
const NAMES = ["慢步","小跑","跑步","疾驰"]
# FEEL-086: trunk follows one load/release wave in canter and gallop.
# The old 12-knot tables had two height peaks plus repeated pitch reversals;
# differencing those knots for the rider amplified the short secondary nods.
# Walk/trot retain their paired support beats. Game-space curves, not mocap.
static func back_height(gait: int, cycle: float) -> float:
 match gait:
  0: return -.5+1.0*cos(TAU*2.0*(cycle-.20))
  1: return -.8+2.0*cos(TAU*2.0*(cycle-.205))
  2: return -1.2+3.0*cos(TAU*(cycle-.43))
  _: return -1.3+3.4*cos(TAU*(cycle-.38))

static func back_pitch(gait: int, cycle: float) -> float:
 match gait:
  0: return .009*sin(TAU*(cycle-.08))
  1: return .006*sin(TAU*2.0*(cycle-.10))
  2: return .021*sin(TAU*(cycle-.20))
  _: return .025*sin(TAU*(cycle-.20))

static func rest_foot(index: int) -> Vector2:
 return REST_FEET[index]

static func segment_lengths(front: bool) -> Dictionary:
 # "pastern" keeps its legacy meaning (fetlock to sole at rest) for reach
 # callers; "pastern_bone" and "hoof" are the two jointed distal segments.
 return {"proximal":FORE_PROXIMAL.length() if front else HIND_PROXIMAL.length(),
  "upper":FORE_RADIUS.length() if front else HIND_TIBIA.length(),
  "lower":FORE_CANNON.length() if front else HIND_CANNON.length(),
  "pastern":PASTERN.length() if front else HIND_PASTERN.length(),
  "pastern_bone":pastern_bone(front).length(),
  "hoof":(FORE_HOOF if front else HIND_HOOF).length()}

static func pastern_bone(front: bool) -> Vector2:
 return (PASTERN-FORE_HOOF) if front else (HIND_PASTERN-HIND_HOOF)

static func fetlock_sink(cycle: float, duty: float, speed: float) -> float:
 # Load rises and falls over stance; zero at touchdown and at lift-off, so
 # the swing and the planted hoof meet without a jump.
 var w = weights(speed)
 var peak = FETLOCK_SINK[0]*w.x+FETLOCK_SINK[1]*w.y+FETLOCK_SINK[2]*w.z+FETLOCK_SINK[3]*w.w
 var load = sin(PI*clampf(cycle/maxf(.01,duty),0.0,1.0))
 return peak*load*load*smoothstep(0,85,speed)

static func rest_flex(front: bool) -> float:
 var upper = FORE_RADIUS if front else HIND_TIBIA
 var lower = FORE_CANNON if front else HIND_CANNON
 return absf(upper.angle_to(lower))

static func _soft_max(a: float, b: float, radius: float) -> float:
 if radius<=.00001: return maxf(a,b)
 var overlap = maxf(0.0,radius-absf(a-b))
 return maxf(a,b)+overlap*overlap/(4.0*radius)

static func weights(speed: float) -> Vector4:
 var a = smoothstep(135,205,speed)
 var b = smoothstep(250,330,speed)
 var c = smoothstep(370,440,speed)
 return Vector4(1-a,a*(1-b),a*b*(1-c),a*b*c)

static func gait_index(speed: float) -> int:
 var w = weights(speed)
 var best = 0
 for i in range(1,4):
  if w[i]>w[best]:
   best = i
 return best

static func frequency(speed: float) -> float:
 var w = weights(speed)
 # Faster travel is visible as both a longer stride and a stronger cadence.
 # The previous trot/canter/gallop rates were almost identical, so urging
 # only stretched the legs across the ground while their rhythm stayed flat.
 return (.88*w.x+1.40*w.y+1.72*w.z+2.05*w.w)*clampf(speed/100.0,.10,1.12)

static func _bump(t: float, center: float, width: float) -> float:
 var x = (t-center)/maxf(.0001,width)
 return exp(-x*x)

static func _jolt(out: Dictionary, jolt: float) -> void:
 # FEEL-097: a lance blow (taken or delivered) knocks the horse back onto its
 # haunches about the saddle pivot: forehand lifts, head flings up, tail
 # whips. Same art-only channels as a hard check; rider anchors untouched.
 if absf(jolt)<.0001:
  return
 out.pitch = float(out.pitch)-.11*jolt
 out.neck = float(out.neck)-.20*jolt
 out.head = float(out.head)+.22*jolt
 out.neck_offset = Vector2(out.neck_offset)+Vector2(-5.0,-4.0)*jolt
 out.tail = float(out.tail)+.35*jolt

static func visual(pose: Dictionary, phase: float, speed: float, moving: bool, drive: float = 0.0, inertia: float = 0.0, clock: float = 0.0, unrest: float = 0.0, jolt: float = 0.0) -> Dictionary:
 # ANIM-091: presentation-only layer on top of the shared rule pose. Extra
 # trunk pitch turns about the SADDLE (horse_skin PIVOT, leg hip pivot), so
 # the seat, rider and every hit anchor stay exactly on the rule pose while
 # the forehand and croup rock, squat on a spurred launch and sit on a stop.
 # Neck, head and tail are art only. Offsets and rider_* are never touched.
 var out = pose.duplicate()
 if not moving:
  # A standing horse is not a statue: periodic head lift and shake, a lowered
  # sniff and a tail swish, deterministic from the presentation clock.
  var lift = _bump(fposmod(clock,5.3),2.0,.35)
  var sniff = _bump(fposmod(clock+2.4,7.9),4.0,.9)
  var swish = _bump(fposmod(clock+1.7,4.1),1.0,.32)
  out.neck = float(pose.neck)-.075*lift+.06*sniff
  out.head = float(pose.head)+.045*lift*sin(clock*16.0)-.03*sniff
  out.tail = float(pose.tail)+.30*swish*sin(clock*9.0)
  _jolt(out,jolt)
  return out
 var w = weights(speed)
 var run = w.z+w.w
 var cycle = fposmod(phase/TAU,1)
 var intensity = smoothstep(0,95,speed)
 # Launch squat shows even from a standstill; a stop needs some travel.
 # Ease the weight shift through neutral. Linear positive/negative halves
 # and abs(drive) made a V-shaped kink as acceleration changed sign, which
 # read as a neck/trunk twitch over an otherwise smooth stride.
 var push = pow(clampf(drive,0.0,1.0),2.0)*smoothstep(0,60,speed)
 var brake = pow(clampf(-drive,0.0,1.0),2.0)*intensity
 var surge = smoothstep(0.0,1.0/1.8,inertia)
 # Forehand rises while the hinds are planted and drops onto the leading
 # fore stance: same phase as back_pitch, so feet and trunk stay matched.
 var rock = (.032*run*sin(TAU*(cycle-.20))+.010*w.y*sin(TAU*2.0*(cycle-.10)))*intensity
 out.pitch = float(pose.pitch)+rock-.040*push-.048*brake
 # The head and neck pump down onto the fore stance in canter and gallop.
 var nod = (.060*run*cos(TAU*(cycle-.50))+.022*w.y*cos(TAU*2.0*(cycle-.25))+.015*w.x*cos(TAU*(cycle-.30)))*intensity
 # Reach through the stride at speed. Preserve the solved trunk and
 # planted hoof trajectories; the neck gives and the tail streams back.
 var extension = smoothstep(205.0,490.0,speed)
 out.neck = float(pose.neck)+nod+.112*push-.14*brake-.06*surge+.068*extension
 out.head = float(pose.head)-nod*.40+.11*brake+.05*surge-.035*extension
 out.neck_offset = Vector2(pose.neck_offset)+Vector2(7.5*push-3.0*brake+3.0*extension,2.0*push-2.5*brake+1.5*extension)
 out.tail = float(pose.tail)+.26*push-.10*brake+.18*extension+.08*run*sin(TAU*(cycle-.60))*intensity
 # FEEL-094: a flailing rider jerks the reins; the horse tosses its head and
 # swishes the tail. Art only (neck/head/tail).
 unrest = clampf(unrest,0.0,1.0)*intensity
 if unrest>0.0:
  # Give and retake the rein smoothly. A clipped sine changed neck speed
  # abruptly at both ends of every tug, even with a steady input state.
  var tug = maxf(0.0,sin(clock*5.1))
  out.neck = float(out.neck)-.07*unrest*tug*tug
  out.head = float(out.head)+.12*unrest*sin(clock*7.3+.6)
  out.tail = float(out.tail)+.22*unrest*sin(clock*6.1)
 _jolt(out,jolt)
 out["push"] = push
 out["brake"] = brake
 return out

static func body(phase: float, speed: float, moving: bool, stability: float = 1.0, drive: float = 0.0, fatigue: float = 0.0, inertia: float = 0.0) -> Dictionary:
 # HORSE-065: fatigue (0 fresh .. 1 spent) lowers the neck and deepens the
 # head nod of a labouring horse. It changes ONLY neck/head, never the saddle
 # offset, pitch or rider values that the rule anchors share.
 fatigue = clampf(fatigue,0.0,1.0)
 if not moving:
  return {"offset":Vector2(0,sin(phase)*.45),"pitch":0.0,"neck":sin(phase)*(.008+.012*fatigue)+.12*fatigue,"head":-sin(phase)*.004-.05*fatigue,"neck_offset":Vector2.ZERO,"tail":sin(phase*.7)*.045,"rider_offset":Vector2.ZERO,"rider_pitch":0.0,"gait":0}
 var w = weights(speed)
 var cycle = fposmod(phase/TAU,1)
 var intensity = smoothstep(0,95,speed)
 var height = 0.0
 var pitch = 0.0
 var delayed_height = 0.0
 var delayed_pitch = 0.0
 for i in range(4):
  # Most frames have one active gait. Skip unused curves, including their
  # delayed rider samples; this function is shared by many hit/art anchors.
  if w[i]<=0.0:
   continue
  height += back_height(i,cycle)*w[i]
  pitch += back_pitch(i,cycle)*w[i]
  delayed_height += back_height(i,cycle-.045)*w[i]
  delayed_pitch += back_pitch(i,cycle-.035)*w[i]
 var run = w.z+w.w
 # The back remains relatively rigid; the entire trunk rocks. Better horses
 # moderate rider transmission without eliminating their visible stride.
 var transmission = clampf(1.0/stability,.82,1.18)
 # Absorption follows the same back curve, including BOTH diagonal trot
 # beats. A separate single sine made alternate trot beats look detached.
 # FIX-085: pelvis follows the actual back, while the bent legs absorb a
 # small phase lag. Transmission rises with travel speed, not spur input;
 # use the SAME gait curves rather than an unrelated bouncing sine.
 var effort = smoothstep(95,500,speed)
 var rider_lag = (delayed_height-height)*(.40+.18*effort)*transmission
 # Compression/extension carries through the waist as well as the hips.
 # This is a deterministic game approximation, not a measured rider model.
 # It strengthens high-speed follow-through without lifting the horse or
 # independently moving the visible lance away from its collision anchor.
 var waist_follow = (height-delayed_height)*(.005+.006*effort)*transmission
 var neck_angle = (.075*run-pitch*.90+delayed_pitch*.35+sin(phase-.5)*(.020*w.x+.012*w.y))*intensity
 neck_angle += (.09+.03*sin(phase-.5))*fatigue*intensity
 # The head counterbalances the SAME trunk loading, instead of bobbing on
 # an unrelated large sine. Acceleration loads the hindquarters and carries
 # the seated rider forward; these offsets are shared with the rule anchors.
 # ANIM-091: the seat is a lagging spring (joust_match seat_drive). When the
 # horse surges ahead of it the rider is thrown back and the seat slides
 # rearward, then he settles into the forward drive lean; a sudden check
 # pitches him forward. Small, shared with rule anchors (seen = hit).
 inertia = clampf(inertia,-1.0,1.0)
 return {"offset":Vector2(sin(phase-.4)*run*.55+drive*1.3,height*intensity+drive*drive*.7),"pitch":pitch*intensity-drive*.018,
  "neck":neck_angle,"head":-neck_angle*.55-pitch*.6+sin(phase-.7)*.012*run*intensity,
  "neck_offset":Vector2(run*(2+2*sin(phase-.3))+3*w.w,run*(1+height*.14))*intensity,
  "tail":(.30*run+sin(phase-1.1)*(.04+.10*run))*intensity,
  "rider_offset":Vector2(-sin(phase)*run*2.2-drive*1.2-inertia*4.0,rider_lag*intensity),
  # Sustained forward carriage reads actual travel, not the spur button.
  # Shared by rule anchors and art; no extra vertical bounce or aim jitter.
  "rider_pitch":(delayed_pitch*.72+waist_follow)*intensity+drive*.060+run*.040+w.w*.025-inertia*.10,"gait":gait_index(speed)}

## FEEL-093 (user: "fast, then it pauses at the back, then fast to the
## front"). The old smootherstep (even with HORSE-065's warp) starts with zero
## velocity AND zero acceleration, so after lift-off the hoof kept sliding
## back with the ground for ~17-20% of the swing before it came forward, then
## whipped through mid-swing. Real hooves break over and come forward at once.
## Velocity profile 12 t (1-t)^2: zero world speed at lift-off but strong
## initial acceleration, peak at one third of the swing, gentle touchdown.
static func delivery(t: float) -> float:
 t = clampf(t,0.0,1.0)
 return t*t*(6.0-8.0*t+3.0*t*t)

static func _swing_point(front: bool, t: float, reach: float, lift: float, run: float) -> Vector2:
 # One C1 trajectory, rather than Catmull-Rom sections with different time
 # scales (the latter changed vertical velocity abruptly at every knot).
 # Both feet deliver monotonically to the world landing target; hind feet
 # must not overshoot that target and whip backwards before touchdown.
 var progress = clampf(t,0,1)
 var delivered = delivery(progress)
 # Clear the ground early while the trunk advances over the planted foot.
 # A symmetric sin² hump lifted too late and forced a straight-chain clamp.
 # FEEL-093: apex follows the earlier delivery (hoof high under the belly).
 var apex = (.34 if front else .40)-.03*run
 var lift_weight = smoothstep(0,apex,progress) if progress<apex else 1.0-smoothstep(apex,1.0,progress)
 return Vector2(lerpf(-reach,reach,delivered),-lift*lift_weight)

# The stride clock and toe trajectory are independent of the joint solve.
# Retiming and committed swings must be able to read them without running IK.
static func leg_cycle(index:int, phase:float, w:Vector4) -> float:
 var touchdown = WALK_TOUCHDOWN[index]*w.x+TROT_TOUCHDOWN[index]*w.y+CANTER_TOUCHDOWN[index]*w.z+GALLOP_TOUCHDOWN[index]*w.w
 return fposmod(phase/TAU-touchdown,1)

const CANTER_DUTY = [.30,.28,.28,.32]
const GALLOP_DUTY = [.20,.22,.22,.26]

static func leg_duty(index:int, w:Vector4) -> float:
 return .68*w.x+.41*w.y+CANTER_DUTY[index]*w.z+GALLOP_DUTY[index]*w.w

static func leg_lift(front:bool, w:Vector4, speed:float) -> float:
 # Hind hooves fold up close (hock and fetlock flex) rather than being flung
 # high behind: lower hind lift than the forelegs (HORSE-065).
 return (15*w.x+(25 if front else 21)*w.y+(33 if front else 27)*w.z+(38 if front else 30)*w.w)*smoothstep(0,85,speed)

static func leg(index: int, phase: float, speed: float, moving: bool, stability: float = 1.0, planted_x: float = INF, override_foot: Vector2 = Vector2.INF, drive: float = 0.0, actual_swing: float = -1.0, cycle_override: float = -1.0, body_pose: Dictionary = {}) -> Dictionary:
 # A renderer may reuse the same pose across its four leg solves this frame.
 # No persistent cache: rules/tests that modify a fighter still get fresh data.
 var pose = body(phase,speed,moving,stability,drive) if body_pose.is_empty() else body_pose
 var hip: Vector2 = Vector2(-18,-168)+(HIP_POINTS[index]-Vector2(-18,-168)).rotated(pose.pitch)+pose.offset
 var front = index>=2
 var w = weights(speed)
 var cycle = fposmod(cycle_override,1.0) if cycle_override>=0 else leg_cycle(index,phase,w)
 var duty = leg_duty(index,w)
 var reach = maxf(0,speed)/maxf(.1,frequency(speed))*duty*.5
 var lift = leg_lift(front,w,speed)
 var foot = rest_foot(index)
 var nominal_contact = not moving or cycle<duty
 var contact = nominal_contact
 var swing = 0.0
 if moving:
  if contact:
   foot.x += lerpf(reach,-reach,cycle/duty)
  else:
   swing = (cycle-duty)/(1-duty)
   foot += _swing_point(front,swing,reach,lift,w.z+w.w)
 if contact and is_finite(planted_x):
  foot.x = planted_x
 if override_foot.is_finite():
  foot = override_foot
 if actual_swing>=0.0:
  contact = false
  swing = clampf(actual_swing,0,1)
 # The shoulder joint glides with the scapular sling. At the ends of a
 # planted stride this small local motion avoids either forcing a wrist
 # bend or stretching the measured limb. It is not additional whole-body
 # bounce and does not affect the rule saddle or rider's aiming rhythm.
 var root_offset = Vector2.ZERO
 if front and moving:
  var stride_x = foot.x-rest_foot(index).x
  var ground_weight = 1.0-smoothstep(0.0,38.0,maxf(0.0,GROUND-foot.y))
  var scapula_activity = smoothstep(0,85,speed)
  # Loading the shoulder cannot vanish as the planted foot passes below
  # the chest. An extension-only dip made the almost straight fore chain
  # run out of reach at midstance and leave the walk on one hind hoof.
  root_offset = Vector2(clampf(stride_x*.22,-8.5,8.5),6.5*ground_weight)*scapula_activity
  hip += root_offset.rotated(float(pose.pitch))
 # Uncurl before touchdown: the last part of swing places a flat hoof,
 # rather than snapping a still-curled toe to the floor on the beat.
 # Faster stride cycles need less distal toe curl: keep the hoof placing
 # forward cleanly rather than flicking through the old deep fold faster.
 var curl = (.28*w.x+.50*w.y+.65*w.z+.66*w.w)*smoothstep(0,85,speed)
 # FEEL-093: curl and fold peak earlier, with the earlier hoof delivery.
 var toe_angle = 0.0 if contact else -sin(PI*smoothstep(0,.72,swing))*curl
 var hoof = FORE_HOOF if front else HIND_HOOF
 var bone = pastern_bone(front)
 var lengths = segment_lengths(front)
 var proximal_length = float(lengths.proximal)
 var upper_length = float(lengths.upper)
 var lower_length = float(lengths.lower)
 # Reach belongs to the entire shoulder/elbow/wrist or hip/stifle/hock
 # chain, not to two equal sticks below a fixed elbow/stifle.
 var maximum_reach = proximal_length+upper_length+lower_length-.03
 # Fetlock suspension: under load the pastern flattens about the coronet of
 # a flat planted hoof, the spring that makes a supporting leg look loaded.
 # It may use only the reach that remains: it never lifts a supporting hoof.
 var sink = 0.0
 if moving and contact:
  var wanted = fetlock_sink(cycle,duty,speed)
  var coronet_probe = foot-hoof
  # Unload BEFORE a planted chain exhausts its reach. Previously the binary
  # clamp permitted a deeply loaded fetlock right up to full extension;
  # the next frame released the hoof and zeroed that flex in one step.
  # Keep the hoof locked and flat. ANIM-105: a seven-unit release ramp
  # compressed recovery into one fast frame (13.6 rad/s at 120Hz). Begin
  # unloading over the final ten units; retain the same loaded peak and
  # exact planted sole, without adding an independent ankle oscillator.
  var extension_room = maximum_reach-(coronet_probe-bone-hip).length()
  wanted *= smoothstep(.35,10.0,extension_room)
  if wanted>0.0 and (coronet_probe-bone.rotated(-wanted)-hip).length()>maximum_reach:
   var low = 0.0
   var high = wanted
   if (coronet_probe-bone-hip).length()>maximum_reach:
    high = 0.0
   for step in range(10):
    var middle = (low+high)*.5
    if (coronet_probe-bone.rotated(-middle)-hip).length()<=maximum_reach:
     low = middle
    else:
     high = middle
   wanted = low
  sink = wanted
 var coronet = foot-hoof.rotated(toe_angle)
 var ankle = coronet-bone.rotated(toe_angle-sink)
 var hip_ray = ankle-hip
 var requested_reach = hip_ray.length()
 var requested_foot = foot
 var reach_limited = false
 if hip_ray.length()>maximum_reach:
  ankle = hip+hip_ray.normalized()*maximum_reach
  coronet = ankle+bone.rotated(toe_angle-sink)
  foot = coronet+hoof.rotated(toe_angle)
  contact = false
  reach_limited = true
  hip_ray = ankle-hip
 if hip_ray.length()<.05:
  ankle = hip+Vector2(0,.05)
  coronet = ankle+bone.rotated(toe_angle-sink)
  foot = coronet+hoof.rotated(toe_angle)
  contact = false
  reach_limited = true
  hip_ray = ankle-hip
 # Angles below are authored departures from a straight distal chain,
 # not clinical goniometer angles. The weight-bearing fore wrist stays
 # almost straight; during swing it folds the cannon BACK under the arm.
 # The hind stifle and hock shorten together through the same three-link
 # solve, respecting their reciprocal action instead of separate hinges.
 var flex = rest_flex(front)
 if moving:
  var fold_activity = smoothstep(0,85,speed)
  if contact:
   var compression = sin(PI*clampf(cycle/maxf(.01,duty),0,1))
   flex += compression*(.025*w.x+.04*w.y+.055*w.z+.07*w.w if front else .045*w.x+.07*w.y+.09*w.z+.11*w.w)*fold_activity
  else:
   var fold = sin(PI*smoothstep(0.0,.76 if front else .80,swing))
   flex += fold*(.60*w.x+1.10*w.y+1.35*w.z+1.50*w.w if front else .36*w.x+.66*w.y+.90*w.z+1.05*w.w)*fold_activity
 var distal_distance = sqrt(maxf(.0001,upper_length*upper_length+lower_length*lower_length+2.0*upper_length*lower_length*cos(flex)))
 var hip_distance = hip_ray.length()
 var minimum_distal = maxf(absf(upper_length-lower_length)+.01,absf(hip_distance-proximal_length)+.001)
 var maximum_distal = minf(upper_length+lower_length-.01,hip_distance+proximal_length-.001)
 if front and moving:
  # During protraction the hoof moves away from the chest while the wrist
  # is still tucked. A purely time-authored wrist curl can demand a distal
  # chain shorter than that geometry permits: acos then hits gamma=0 and
  # whips the elbow forward. Unfold the wrist with reach BEFORE that pole
  # singularity. Fade the preference to zero at the sole so support and
  # touchdown retain their full reach and the world's locked hoof target.
  var airborne = smoothstep(0.0,18.0,maxf(0.0,GROUND-requested_foot.y))*smoothstep(0,85,speed)
  var pole_angle = deg_to_rad(20.0)*airborne
  var pole_distance = sqrt(maxf(.0001,proximal_length*proximal_length+hip_distance*hip_distance-2.0*proximal_length*hip_distance*cos(pole_angle)))
  minimum_distal = maxf(minimum_distal,minf(pole_distance,maximum_distal))
 # Anticipate the edge of the IK envelope instead of hitting a hard acos
 # singularity and reversing the wrist/elbow on the following frame.
 var soft_radius = minf(2.0*smoothstep(0,85,speed) if moving else 0.0,(maximum_distal-minimum_distal)*.4)
 distal_distance = _soft_max(distal_distance,minimum_distal,soft_radius)
 distal_distance = -_soft_max(-distal_distance,-maximum_distal,soft_radius)
 distal_distance = clampf(distal_distance,minimum_distal,maximum_distal)
 var proximal_bend = acos(clampf((proximal_length*proximal_length+hip_distance*hip_distance-distal_distance*distal_distance)/(2.0*proximal_length*hip_distance),-1,1))
 var proximal_angle = hip_ray.angle()+proximal_bend*(1 if front else -1)
 var proximal_limited = false
 if not front:
  # The femur is mostly buried in the muscular hindquarter. Unbounded
  # pole-angle solutions fanned it nearly horizontal during protraction,
  # pulling that entire skin patch into a triangular wing. Keep a compact
  # thigh envelope; the tibia/hock takes the remaining distal articulation.
  var local_angle = angle_difference(float(pose.pitch),proximal_angle)
  var limited_angle = clampf(local_angle,deg_to_rad(50),deg_to_rad(105))
  proximal_limited = absf(limited_angle-local_angle)>.0001
  proximal_angle = limited_angle+float(pose.pitch)
 var proximal = hip+Vector2.from_angle(proximal_angle)*proximal_length
 var ray = ankle-proximal
 if ray.length()>upper_length+lower_length-.01:
  ankle = proximal+ray.normalized()*(upper_length+lower_length-.01)
  coronet = ankle+bone.rotated(toe_angle-sink)
  foot = coronet+hoof.rotated(toe_angle)
  contact = false
  reach_limited = true
  ray = ankle-proximal
 var distance = maxf(.001,ray.length())
 var bend = acos(clampf((upper_length*upper_length+distance*distance-lower_length*lower_length)/(2.0*upper_length*distance),-1,1))
 var knee = proximal+ray.normalized().rotated(bend*(-1 if front else 1))*upper_length
 return {"hip":hip,"proximal":proximal,"knee":knee,"ankle":ankle,"coronet":coronet,"foot":foot,"sink":sink,"contact":contact,"nominal_contact":nominal_contact,"cycle":cycle,"toe_angle":toe_angle,"front":front,"swing":swing,"reach":reach,"duty":duty,"lift":lift,"root_offset":root_offset,"reach_limited":reach_limited,"requested_flex":flex,"requested_reach":requested_reach,"maximum_reach":maximum_reach,"requested_foot":requested_foot,"proximal_limited":proximal_limited}

static func touchdown_indices(previous_phase: float, current_phase: float, speed: float) -> Array[int]:
 var result: Array[int] = []
 var w=weights(speed)
 for i in range(4):
  if leg_cycle(i,current_phase,w)<leg_cycle(i,previous_phase,w):
   result.append(i)
 return result
