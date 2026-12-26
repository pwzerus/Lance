extends Control
## Presentation reads resolved state. No hit prediction and no rules here.
# Keep the base-font reference for existing shield/heraldry QA consumers.
# Actual HUD text uses the shared 500-weight variation below.
const FONT = preload("res://assets/fonts/NotoSansSC.ttf")
const INK = Color("eee6cc")
const MUTED = Color("9fae9f")
var fighters: Array = []
var events: Array = []
var pass_number = 1
var pass_limit167 = 3
var history = false
var attack_passes139: Array = []
var arena = true
var minimal113 = true
var drill153 = ""
var contact_active113 = false
var _signature = ""
var _backdrop: Node2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_backdrop = Node2D.new()
	# Behind the HUD's labels, not over the contact messages at y=110.
	_backdrop.z_index = -1
	_backdrop.draw.connect(_draw_backdrop)
	add_child(_backdrop)

func _draw_backdrop() -> void:
	if history or fighters.size()!=2: return
	if minimal113:
		for panel in [Rect2(14,58,410,62),Rect2(1016,58,410,62),Rect2(650,58,140,62)]:
			_backdrop.draw_rect(panel,Color("14231d"))
		return
	for panel in [Rect2(14,58,538,84),Rect2(908,58,518,84)]:
		_backdrop.draw_rect(panel,Color("14231d"))
		_backdrop.draw_line(panel.position+Vector2(0,83),panel.end,Color("435244"),1)
	_backdrop.draw_rect(Rect2(686,58,68,22),Color("14231d"))

func refresh(current: Array, contacts: Array, pass_index: int) -> void:
	fighters=current
	events=contacts
	pass_number=pass_index
	# Quantise only the readout, never physics. Redraw only while visible and
	# when an actual meter or contact changes (prevents hidden result churn).
	var values: Array = [history,arena,pass_number,contacts.size(),minimal113,contact_active113]
	for f in fighters:
		values.append(_guard_readout(f))
		values.append(support_text153(f))
		values.append(roundi(float(f.get("seat_support",1.0))*100))
		values.append(roundi(float(f.get("guard_arm",100.0))))
		values.append(bool(f.get("broken",false)))
		for key in ["ko","dead","unseated","unconscious"]:values.append(bool(f.get(key,false)))
		for key in ["hp","balance","shield","durability","score","stamina","speed","lance_stability","injury"]:
			values.append(roundi(float(f.get(key,0))* (100 if key=="lance_stability" else 1)))
	var signature=str(values)
	if signature!=_signature:
		_signature=signature
		if is_visible_in_tree():
			queue_redraw()
			if _backdrop: _backdrop.queue_redraw()

func text(value: String, at: Vector2, color: Color=INK, font_size: int=14) -> void:
	var font = UIFactory.theme().default_font
	if UIFactory.Lingo.english:
		# The gauges leave fixed gaps. English stays within the old column.
		var room = UIFactory.face("body").get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*1.22
		room = maxf(room,40)
		value = UIFactory.Lingo.say(value)
		font_size += 1
		while font_size>10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>room: font_size -= 1
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func bar(rect: Rect2, fraction: float, color: Color, reverse: bool=false) -> void:
	draw_rect(rect,Color("111c18"))
	var fill=rect.grow(-1)
	var amount=clampf(fraction,0,1)
	fill.size.x*=amount
	if reverse: fill.position.x=rect.end.x-1-fill.size.x
	draw_rect(fill,color)
	draw_rect(rect,Color("536258"),false,1)

func pips(origin: Vector2, count: int, reverse: bool=false) -> void:
	for i in range(15):
		var at=origin+Vector2((-1 if reverse else 1)*i*12,0)
		draw_circle(at,3.3,Color("e2bd66") if i<count else Color("34483d"))

static func contact_text(hit: Dictionary) -> String:
	var result=_contact_text120(hit)
	if hit.get("broke",false):
		result+=" · "+({0:"你断枪",1:"对手断枪"}.get(int(hit.get("attacker",-1)),"断枪"))
	return result

static func _contact_text120(hit:Dictionary)->String:
	if hit.get("zone","")=="lance" and hit.get("unseated",false):return "持枪承压落马"
	if hit.get("zone","")=="seat":
		if hit.get("dead",false):return "阵亡后滑脱"
		return "昏厥后滑脱" if hit.get("ko_reason","")=="slip" else "失衡落马"
	var part={"head":"头","body":"胸","flank":"腹","shield":"盾"}.get(str(hit.get("zone","")),"")
	if hit.get("dead",false): return part+" 致命"
	if hit.get("unseated",hit.get("ko",false)): return "失衡落马" if hit.get("zone","")=="seat" else part+" 击落"+(" · 破盾" if hit.get("shield_broke",false) else "")
	if hit.get("unconscious",false): return "伤重退赛" if hit.get("ko_reason","")=="health" else "昏厥"
	if part=="盾":return "盾牌击破" if hit.get("shield_broke",false) else preload("res://scripts/core/contact_feedback.gd").shield_text(hit)
	if hit.get("glanced",false): return part+(" 滑开" if part=="盾" else "擦过")
	return part+(" 重击" if float(hit.get("damage",0))>=35 else " 命中")

static func score_text(hit: Dictionary) -> String:
	if hit.is_empty(): return ""
	var points=int(hit.get("points",0))
	if points<=0: return "未计分"
	var contact="盾击" if hit.get("zone","")=="shield" else ("实击" if hit.get("attaint",false) else "轻触")
	if hit.get("broke",false) and not hit.get("glanced",false): contact+="＋断枪"
	return "%d分 · %s" % [points,contact]

func figure(at: Vector2, hit: Dictionary, scale_value: float=1) -> void:
	var base=Color("526357")
	var zone=str(hit.get("zone",""))
	var hit_color=Color("e0ae59") if zone=="shield" else Color("db7357")
	if hit.get("glanced",false): hit_color=Color("8fc3d1")
	var head=at+Vector2(0,-17)*scale_value
	draw_circle(head,6*scale_value,hit_color if zone=="head" else base)
	draw_rect(Rect2(at+Vector2(-9,-8)*scale_value,Vector2(18,16)*scale_value),hit_color if zone=="body" else base)
	draw_rect(Rect2(at+Vector2(-8,9)*scale_value,Vector2(16,10)*scale_value),hit_color if zone=="flank" else base)
	for side in [-1,1]:
		draw_line(at+Vector2(side*6,18)*scale_value,at+Vector2(side*10,31)*scale_value,base,5*scale_value)
		draw_line(at+Vector2(side*10,-3)*scale_value,at+Vector2(side*17,13)*scale_value,base,4*scale_value)
	var shield=PackedVector2Array([Vector2(-25,-9),Vector2(-11,-9),Vector2(-11,10),Vector2(-18,21),Vector2(-25,10)])
	for i in range(shield.size()): shield[i]=at+shield[i]*scale_value
	draw_colored_polygon(shield,hit_color.darkened(.25) if zone=="shield" else base.darkened(.3))
	if zone=="shield":
		var marker={"center":Vector2(-18,2),"face":Vector2(-21,-3),"rim":Vector2(-25,10)}.get(str(hit.get("shield_region","face")),Vector2(-21,-3))
		draw_circle(at+marker*scale_value,3*scale_value,hit_color.lightened(.3))

func _draw() -> void:
	if history:
		_draw_history()
		return
	if fighters.size()!=2: return
	if minimal113:
		_draw_minimal113()
		_draw_equipment113()
		return
	for i in range(2):
		var f: Dictionary=fighters[i]
		var x=24.0 if i==0 else 984.0
		text("你的骑手" if i==0 else "对手",Vector2(x,73),MUTED,15)
		if i==1: text(_guard_readout(f),Vector2(x+90,73),INK,14)
		text("生命",Vector2(x,94),INK,15)
		text("支撑",Vector2(x,116),INK,15)
		bar(Rect2(x+42,81,384,13),float(f.hp)/100,Color("b85d4c"),i==1)
		var seat=float(f.get("seat_support",1.0))
		bar(Rect2(x+42,103,384,9),seat,Color("ed9168") if seat<.35 else Color("d2b16b"),i==1)
		if arena and drill153.is_empty():
			pips(Vector2(x+(381 if i==1 else 46),130),int(f.get("score",0)),i==1)
		var latest: Dictionary={}
		for event in events:
			if int(event.defender)==i: latest=event
		figure(Vector2(521 if i==0 else 933,89),latest,.85)
	if drill153.is_empty():
		for i in range(pass_limit167):
			draw_circle(Vector2(720+(i-(pass_limit167-1)*.5)*18,69),4,Color("e1c27a") if i<pass_number else Color("394a3e"))
	else:
		text("防守",Vector2(706,74),INK,14)
	_draw_equipment113()

func _draw_equipment113() -> void:
	var player: Dictionary=fighters[0]
	if player.get("unseated",false):return
	var broken = bool(player.get("broken",false))
	if drill153.is_empty():
		text("残枪" if broken else "枪稳",Vector2(404,772),Color("e0ae59") if broken else MUTED,13)
		bar(Rect2(446,761,194,9),0.0 if broken else float(player.lance_stability),Color("a5b484"))
	else:
		var support=clampf(float(player.get("seat_support",1.0)),0,1)
		text("支撑",Vector2(404,772),MUTED,13)
		bar(Rect2(446,761,194,9),support,Color("ed9168") if support<.35 else Color("a5b484"))
	text("盾牌",Vector2(658,772),MUTED,13)
	bar(Rect2(700,761,194,9),float(player.shield)/maxf(1,float(player.stats.get("shield_capacity",150))),Color("7da7a6"))

static func rider_state113(f: Dictionary) -> String:
	if f.get("dead",false):return "阵亡"
	if f.get("unseated",false):return "落马"
	if f.get("unconscious",false):return "昏厥"
	if float(f.get("hp",100))<35 or float(f.get("injury",0))>.60:return "重伤"
	if float(f.get("injury",0))>.15:return "受创"
	return ""

static func support_text153(f:Dictionary)->String:
	if f.get("ko",false):return ""
	if float(f.get("seat_support",1.0))<.35:return "将离鞍"
	var state=int(f.get("seat_warning153",0))
	if state>0 and float(f.get("rear_motion153",0.0))>.32:return "重心后移"
	if state==2:return "失稳"
	if state==1:return "承压"
	return "坐稳"

static func _guard_readout(f: Dictionary) -> String:
	if float(f.shield)<=0: return "盾碎"
	var position=float(f.get("guard",.43))
	if f.has("_body_pose115"):
		var pose:Dictionary=f._body_pose115
		var local:Vector2=Transform2D(pose.pose.torso_transform).affine_inverse()*Vector2(pose.shield_center)
		position=clampf((-4.0-local.y)/105.0,0.0,1.0)
	if position<.18:return "护腹"
	if position<.32:return "胸腹之间"
	if position<.60:return "护胸"
	if position<.82:return "头胸之间"
	return "护头"

func _draw_minimal113() -> void:
	for i in range(2):
		var f:Dictionary=fighters[i]
		var x=24.0 if i==0 else 1066.0
		var condition=rider_state113(f)
		text(("你" if i==0 else "对手")+(" · "+condition if not condition.is_empty() else ""),Vector2(x,77),INK,15)
		var shield_fraction=float(f.shield)/maxf(1.0,float(f.stats.get("shield_capacity",95)))
		var shield_state="盾已碎" if shield_fraction<=0 else ("盾将破" if shield_fraction<.35 else ("盾受损" if shield_fraction<.85 else "盾完好"))
		var weapon="断枪" if f.broken else ("枪受损" if float(f.durability)<float(f.stats.get("durability",100))*.5 else "枪完好")
		if f.get("unseated",false):
			weapon="枪脱手"
		elif i==1:
			var support=support_text153(f)
			text(_guard_readout(f)+(" · "+support if not support.is_empty() else ""),Vector2(x+88,77),INK,14)
		elif condition.is_empty() and int(f.get("seat_warning153",0))>0:
			text(support_text153(f),Vector2(x+32,77),Color("ffca83"),14)
		text(weapon+" · "+shield_state,Vector2(x+(235 if i==1 else 130),77),Color("e0ae59") if f.broken or shield_fraction<.35 else MUTED,13)
		if i==0 and shield_fraction>0 and not f.get("unseated",false):
			# Local arm reserve is independent of shield durability and HP.
			var reserve=clampf(float(f.get("guard_arm",100.0))*.01,0.0,1.0)
			var ink=Color("d35d40") if reserve<.35 else (Color("e0ae59") if reserve<.65 else Color("7da7a6"))
			text("盾臂",Vector2(x+247,77),ink,13)
			bar(Rect2(x+279,68,71,8),reserve,ink)
		bar(Rect2(x,86,350,10),float(f.hp)/100,Color("b85d4c"),i==1)
		if contact_active113:
			var latest:Dictionary={}
			for event in events:
				if int(event.get("defender",-1))==i and event.get("type","hit")=="hit" and int(event.get("pass",pass_number))==pass_number:latest=event
			if not latest.is_empty():
				figure(Vector2(401 if i==0 else 1040,83),latest,.58)
				var hp_after:=float(latest.get("defender_hp_after",f.hp))
				var hp_before:=float(latest.get("defender_hp_before",hp_after))
				var lost:=maxf(0,hp_before-hp_after)
				var start:=100.0-hp_before if i==1 else hp_after
				if lost>0:
					draw_rect(Rect2(x+1+3.48*start,87,3.48*lost,8),Color("e8af79"))
				var change:="生命 −%d"%roundi(lost) if lost>=.5 else ("轻伤 <1" if lost>0 else "未损生命")
				text(change,Vector2(x,114),Color("f0c292"),14)
	if not drill153.is_empty():
		text(drill153,Vector2(680,84),INK,20)
		text("单枪防守",Vector2(692,106),MUTED,14)
		return
	var middle="%d : %d"%[int(fighters[0].get("score",0)),int(fighters[1].get("score",0))] if arena else "实战"
	var font=UIFactory.theme().default_font
	text(middle,Vector2(720-font.get_string_size(UIFactory.Lingo.say(middle),HORIZONTAL_ALIGNMENT_LEFT,-1,22).x*.5,82),INK,22)
	for i in range(pass_limit167):draw_circle(Vector2(720+(i-(pass_limit167-1)*.5)*18,102),3.5,Color("e1c27a") if i<pass_number else Color("394a3e"))

# An impact may eject a rider several physics ticks after damage was
# recorded. Show the final outcome on that strike, keeping its original
# points, damage, location, shield and lance break. A slip, a later pass
# or the rider's own recoil cannot award a knockdown to the other player.
static func history_hit139(log_entries:Array, attacker:int, round_id:int) -> Dictionary:
	var strike:Dictionary={}
	for event in log_entries:
		if int(event.get("pass",1))!=round_id or int(event.get("attacker",-1))!=attacker: continue
		if event.get("type","hit")=="hit":
			strike=event
		elif event.get("type")=="unseat" and not strike.is_empty() and event.get("ko_reason")=="impact":
			if not event.get("unseated",false) or event.get("defender")!=1-attacker: continue
			if strike.get("defender")!=event.defender or strike.get("zone")!=event.get("zone"): continue
			var final_hit=strike.duplicate()
			final_hit.unseated=true
			return final_hit
	return strike

func _draw_history() -> void:
	# LEVEL-167: five narrow columns drop the figure and keep every word.
	var narrow = pass_limit167>3
	var column = 706.0/pass_limit167 if narrow else 234.0
	var left = 9 if narrow else 67
	for attacker in range(2):
		for pass_index in range(1,pass_limit167+1):
			var at=Vector2((pass_index-1)*column,attacker*79)
			draw_rect(Rect2(at,Vector2(column-(5 if narrow else 8),72)),Color("182b23"))
			var hit=history_hit139(events,attacker,pass_index)
			if not narrow: figure(at+Vector2(36,31),hit,.72)
			var turn = "末轮" if pass_index==3 and pass_limit167==3 else ["首轮","次轮","三轮","四轮","五轮"][pass_index-1]
			text(("你出枪" if attacker==0 else "对手出枪")+"  "+turn,at+Vector2(left,18),MUTED,14)
			var description = ("未进行" if pass_index>pass_number else "未命中") if hit.is_empty() else (_contact_text120(hit) if narrow else contact_text(hit)) # The score line below already names a broken lance.
			if attacker==1 and hit.is_empty() and pass_index<=pass_number and not attack_passes139.is_empty() and pass_index not in attack_passes139:
				description="仅防守"
			# Keep all three outcomes within the 159px text column.
			if hit.get("unseated",false) and hit.get("shield_broke",false) and hit.get("broke",false) and not hit.get("dead",false):
				description="破盾击落 · 断枪"
			text(description,at+Vector2(left,39),INK,14 if narrow else 17)
			if arena:
				text(score_text(hit),at+Vector2(left,61),Color("dfc485"),14)
			else:
				text("损伤",at+Vector2(left,61),MUTED,11)
				bar(Rect2(at+Vector2(left+30,52),Vector2(90 if narrow else 114,8)),float(hit.get("damage",0))/100,Color("cc7457"))
