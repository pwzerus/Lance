extends Node2D
## Read-only projection of the current tip height. It neither aims nor predicts AI decisions.
const Model = preload("res://scripts/core/joust_match.gd")
const WindowActivity = preload("res://scripts/core/window_activity.gd")
const COLORS = {"head":Color("f18d83"),"body":Color("7bd9e3"),"flank":Color("efb566"),"shield":Color("f4dc82"),"miss":Color("a8ad9b")}
const NAMES = {"head":"头部","body":"胸部","flank":"腰腹","shield":"盾牌格挡","miss":"偏离骑手"}
var match_model: JoustMatch
var enabled = true
var source148:Node2D
var shield_offset148=Vector2.ZERO
var reading: Dictionary = {"zone":"miss","point":Vector2.ZERO}

static func contact_name(event: Dictionary) -> String:
	if event.zone=="head" and event.get("glanced",false):return "头盔擦过"
	if event.zone=="head" and event.has("head_outcome"):
		var outcome = str(event.head_outcome)
		if outcome=="fatal": return "头部 · 致命重击"
		if outcome=="cumulative_fatal": return "头部 · 累积重创"
		if outcome=="helmet_block": return "头盔抵挡 · 已受重创"
		if outcome=="glance": return "头盔擦过"
		if float(event.get("head_load",0.0))>=Model.WAR_HEAD_LOAD_LIMIT*.5: return "头部重创 · 再中危险"
		return {"broken":"头部命中 · 残枪冲力弱","unsteady":"头部命中 · 枪未稳","low_speed":"头部命中 · 冲力不足","solid":"头部 · 正面受创"}.get(str(event.get("head_reason","solid")),"头部命中")
	if event.zone=="shield":
		return Model.Feedback.shield_text(event)
	return {"head":"头盔 / 头部","body":"胸甲 / 躯干","flank":"腰腹"}.get(str(event.zone),str(event.zone))

static func contact_color(event: Dictionary) -> Color:
	if event.zone=="shield" and event.get("glanced",false):return Color("8fcfe0")
	if event.zone=="shield" and event.get("shield_region","")=="rim":
		return Color("ffb35c")
	return COLORS.get(str(event.zone),COLORS.body)

static func project(model: JoustMatch, attacker_index: int = 0) -> Dictionary:
	var attacker = model.fighters[attacker_index]
	var defender = model.fighters[1-attacker_index]
	var tip = Model.tip_position(attacker)
	var result = {"zone":"miss","point":tip,"tip":tip,"active":false}
	if model.phase not in ["ready","charge"] or attacker.ko or defender.ko or attacker.dead or defender.dead or attacker.acted:
		return result
	var direction = int(attacker.direction)
	if (float(defender.x)-float(attacker.x))*direction<0:
		return result
	result.active = true
	result.head_height=Model.head_position(defender).y
	result.flank_height=Model.flank_position(defender).y
	var nearest = INF
	for part in ["head","body","flank","neck","shield"]:
		var zone = "body" if part=="neck" else part
		if zone=="shield" and float(defender.shield)<=0:
			continue
		var center = Model.head_position(defender) if zone=="head" else (Model.body_position(defender) if zone=="body" else (Model.flank_position(defender) if zone=="flank" else Model.shield_position(defender)))
		if zone=="shield":
			var points = Model.Shield.world_polygon(center,Model.shield_angle(defender),int(defender.direction),str(defender.stats.get("shield_shape","kite")),float(defender.stats.get("shield_scale",1.0)))
			var fraction = Model.Shield.segment_fraction(tip,tip+Vector2(direction*20000,0),points)
			if fraction>=0 and fraction*20000<nearest:
				nearest = fraction*20000
				result.zone = zone
				result.point = center
				result.entry=tip+Vector2(direction*20000,0)*fraction
			continue
		var radius = {"head":24.0,"body":30.0,"flank":22.0,"shield":38.0,"neck":Model.NECK_RADIUS163}[part]
		if part=="neck": center = Model.neck_between163(Model.body_position(defender),Model.head_position(defender))
		var dy = tip.y-center.y
		if absf(dy)>radius:
			continue
		var half_chord = sqrt(maxf(0,radius*radius-dy*dy))
		var horizontal = (center.x-tip.x)*direction
		if horizontal+half_chord<0:
			continue # The entire region has already passed the tip.
		var entry = maxf(0,horizontal-half_chord)
		if entry<nearest:
			nearest = entry
			result.zone = zone
			result.point = center
			result.entry=tip+Vector2(direction*entry,0)
			result.height_offset=dy
			result.incidence=sqrt(maxf(0.0,1.0-dy*dy/(radius*radius)))
	return result

static func line_text(reading:Dictionary)->String:
	if not reading.get("active",false):return ""
	if reading.zone=="head":
		if float(reading.get("incidence",0))<.60:return "当前枪线 · 头盔外缘，容易擦过"
		return "当前枪线 · 头盔中部"
	if reading.zone=="shield":return "当前枪线 · 先遇盾牌"
	if reading.zone=="miss" and reading.has("head_height"):
		if Vector2(reading.tip).y<float(reading.head_height)-24:return "枪线过高 · 稍压低枪尖"
		if Vector2(reading.tip).y>float(reading.flank_height)+22:return "枪线过低 · 稍抬高枪尖"
	return "当前枪线 · "+NAMES.get(str(reading.zone),"偏离骑手")

func _process(_delta: float) -> void:
	# A finished battle keeps processing behind its result panel. Hidden
	# windows must not enqueue canvas work; WindowActivity redraws on restore.
	if WindowActivity.suspended():
		return
	if match_model:
		reading = project(match_model)
	queue_redraw()

func _draw() -> void:
	if WindowActivity.suspended():
		return
	if not enabled or not reading.get("active",false):
		return
	var color = COLORS[reading.zone]
	var tip = Vector2(reading.tip)
	if is_instance_valid(source148):tip+=source148.tip_offset148
	# A hollow diamond leaves the actual point and the opponent silhouette visible.
	draw_polyline(PackedVector2Array([tip+Vector2(0,-9),tip+Vector2(9,0),tip+Vector2(0,9),tip+Vector2(-9,0),tip+Vector2(0,-9)]),color,2)
	if reading.zone=="miss":
		return
	# Mark the projected entry height, not a centred head bracket which
	# falsely makes an edge-height graze look like a clean centre strike.
	var point = Vector2(reading.get("entry",reading.point))
	if reading.zone=="shield":
		if is_instance_valid(source148) and match_model:point+=source148.cue_delta155(match_model.fighters[1],point)
		point+=shield_offset148
	if reading.zone=="head" and float(reading.get("incidence",1))<.60:color=Color("8fc3d1")
	draw_line(point+Vector2(-8,-5),point+Vector2(-8,5),Color(color,.85),2)
	draw_line(point+Vector2(-8,0),point+Vector2(8,0),Color(color,.85),2)
