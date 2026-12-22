extends RefCounted
## PACE-155. Read-only snapshots of actual bounded stamina. No input replay,
## estimations from animation time or access to the player's save.
const Horse=preload("res://scripts/core/horse_condition.gd")
var tracks:Array=[[],[]]

func begin(number:int,riders:Array)->void:
	for i in 2:
		var track:Array=tracks[i]
		if not track.is_empty() and track.back().number==number:continue
		var f:Dictionary=riders[i]
		var recovered=0.0 if track.is_empty() else float(f.stamina)-float(track.back().finish)
		track.append({"number":number,"load":Horse.load_kg(f.stats),"capacity":Horse.capacity_kg(f.stats),
			"start":f.stamina,"finish":f.stamina,"rest":recovered,"low":f.stamina,
			"elapsed157":0.0,"first_spur157":-1.0,"spent":0.0,"recovered":0.0,"urged":0.0,"tired":0.0,"peak":0.0,"point":""})

func tick(index:int,f:Dictionary,dt:float)->void:
	var row:Dictionary=tracks[index].back()
	if f.boost and row.first_spur157<0.0:row.first_spur157=row.elapsed157
	row.elapsed157+=dt
	var used=float(row.finish)-float(f.stamina)
	row.spent+=maxf(used,0.0)
	row.recovered+=maxf(-used,0.0)
	row.low=minf(float(row.low),float(f.stamina))
	row.finish=f.stamina
	row.peak=maxf(float(row.peak),float(f.speed))
	if f.boost:row.urged+=dt
	if f.stamina<Horse.TIRED:row.tired+=dt

func mark(riders:Array,point:String)->void:
	# Both horses sampled on the same physics tick, before knockback.
	for i in 2:
		if tracks[i].is_empty():continue
		var row:Dictionary=tracks[i].back()
		if row.point!="":continue
		row.point=point
		row.reserve=riders[i].stamina
		row.speed=riders[i].speed
		row.stride=float(riders[i].get("stride156",0.0))
		row.ceiling=minf(Horse.gallop_ceiling(row.reserve),Horse.stride_ceiling(row.stride))
		row.urged_to_point=row.urged

# Snapshot both sides before any hit in this step applies recoil.
# Keep one observation per weapon per pass, independent of draw rate.
func record157(contacts:Array,riders:Array)->void:
	for contact in contacts:
		var side=int(contact.attacker)
		if tracks[side].is_empty():continue
		var row:Dictionary=tracks[side].back()
		if row.has("hit157"):continue
		var striker:Dictionary=riders[side]
		var defender:Dictionary=riders[1-side]
		row.hit157={"time":row.elapsed157,"speed":striker.speed,"zone":contact.zone,
			"adjust":striker.get("redirect157",false),"stable":striker.lance_stability,
			"guard":defender.guard,"rate":defender.guard_rate,"intact":defender.shield>0,
			"own_shield":striker.shield>0,
			"simultaneous":contacts.size()>1}

static func advice(rows:Array)->String:
	if rows.is_empty():return "尚未起跑。"
	var last:Dictionary=rows.back()
	if last.point=="":return "本轮在交锋前结束。"
	if last.reserve<Horse.TIRED:
		if rows.size()>1 and last.start<Horse.TIRED and rows[-2].urged-rows[-2].get("urged_to_point",0.0)>.45:
			return "起跑时马力不足。上一轮交错后松开催马，为下一轮保留体力。"
		if last.load>last.capacity:
			return "负重超过承载，交锋前已疲劳。换承载更高的坐骑，或减轻衣甲。"
		return "交锋时马力已限制冲速。缩短持续催马的时间，接近对手时再发力。"
	if last.get("stride",1.0)<Horse.STRIDE_READY and last.urged_to_point>=.8:
		return "步幅尚未完全展开。起步时先催马，途中松开恢复马力，接近对手时再冲刺。"
	if last.urged_to_point<0.8:return "交锋前催马时间较短。提前起速，让坐骑有时间提速。"
	if last.finish+15.0<last.reserve:return "交锋后仍在消耗马力。多轮比赛中，越过对手后松开催马可保留体力。"
	return "交锋时马力充足，冲速上限未受疲劳影响。"
