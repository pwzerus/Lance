extends Control
## Opt-in review of actual first contacts. No simulation, aim or rule writes.
signal closed
signal practice_requested
const UI=preload("res://scripts/ui/ui_factory.gd")
const Cues=preload("res://scripts/visual/combat_cues.gd")
const Feedback=preload("res://scripts/core/contact_feedback.gd")
const Report=preload("res://scripts/ui/combat_report.gd")
var contacts:Array=[]
var mode="arena"
var choices=[[],[]]
var selected=[0,0]
var cards=[]
var diagrams=[]
var explanations=[]
var actions=[]
var equipment_labels=[]
var round_pickers=[]

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo:
		var keys=[event.keycode,event.physical_keycode]
		if KEY_ESCAPE in keys:
			get_viewport().set_input_as_handled()
			closed.emit()
		elif KEY_R in keys or KEY_H in keys:
			# Modal keys must not replay/exit the finished Battle underneath.
			get_viewport().set_input_as_handled()

class ContactDiagram extends Control:
	var event:Dictionary={}
	func show_event(value:Dictionary)->void:
		event=value
		queue_redraw()
	func _draw()->void:
		var data:Dictionary=event.get("contact_geometry",{})
		if not data.has("body") or not data.get("point") is Vector2:return
		var origin=Vector2(data.body)
		var incoming=Vector2(data.get("incoming",Vector2.RIGHT)).normalized()
		if incoming.length_squared()<.1:incoming=Vector2.RIGHT
		var entry=Vector2(data.point)
		var bounds=Rect2(origin-Vector2.ONE*32,Vector2.ONE*64)
		for zone in ["head","body","flank"]:
			if not data.get(zone) is Vector2:continue
			var radius=float({"head":24,"body":30,"flank":22}[zone])
			bounds=bounds.expand(Vector2(data[zone])-Vector2.ONE*radius).expand(Vector2(data[zone])+Vector2.ONE*radius)
		for point in data.get("shield",PackedVector2Array()):bounds=bounds.expand(point)
		bounds=bounds.expand(entry).expand(entry-incoming*52).grow(10)
		var fit=minf(1.25,minf((size.x-12)/maxf(1,bounds.size.x),(size.y-12)/maxf(1,bounds.size.y)))
		var mapping=Transform2D(0,size*.5-bounds.get_center()*fit).scaled_local(Vector2(fit,fit))
		for zone in ["head","body","flank"]:
			if not data.get(zone) is Vector2:continue
			var point=mapping*Vector2(data[zone])
			var color=Color("47665b") if event.get("zone","")!=zone else Color("ce8460")
			draw_circle(point,float({"head":24,"body":30,"flank":22}[zone])*fit,color)
			draw_arc(point,float({"head":24,"body":30,"flank":22}[zone])*fit,0,TAU,40,Color("d4dec6"),1.0)
		var shield:PackedVector2Array=data.get("shield",PackedVector2Array())
		if shield.size()>=3:
			var points=PackedVector2Array()
			for point in shield:points.append(mapping*point)
			draw_colored_polygon(points,Color("a08348",.8))
			points.append(points[0]);draw_polyline(points,Color("e8c77f"),2)
			var center := Vector2.ZERO
			for vertex in shield:center += mapping*vertex
			center/=shield.size()
			var label_at := center
			for zone in ["head","body","flank"]:
				if data.get(zone) is Vector2 and center.distance_to(mapping*Vector2(data[zone]))<32:
					label_at.x=clampf(center.x-42*signf(incoming.x if absf(incoming.x)>.1 else 1.0),16,size.x-16)
					draw_line(center,label_at,Color("e8c77f"),1.5)
					break
			_caption(label_at,"盾")
		for zone in ["head","body","flank"]:
			if data.get(zone) is Vector2:
				_caption(mapping*Vector2(data[zone]), {"head":"头","body":"胸","flank":"腹"}[zone])
		var hit=mapping*Vector2(data.point)
		var tail=mapping*(entry-incoming*52)
		draw_line(tail,hit,Color("f6e1a5"),3)
		draw_line(hit,hit-incoming.rotated(.45)*12,Color("f6e1a5"),2)
		draw_line(hit,hit-incoming.rotated(-.45)*12,Color("f6e1a5"),2)
		draw_circle(hit,5,Color("dd7059") if not event.get("glanced",false) else Color("8fc3d1"))
		draw_arc(hit,9,0,TAU,24,Color("fff1d1"),2)

	func _caption(center:Vector2, caption:String)->void:
		var font=UI.theme().default_font
		var baseline=center+Vector2(-15,6)
		draw_string_outline(font,baseline,caption,HORIZONTAL_ALIGNMENT_CENTER,30,17,3,Color("202820"))
		draw_string(font,baseline,caption,HORIZONTAL_ALIGNMENT_CENTER,30,17,Color("fff3d6"))

func _ready()->void:
	size=Vector2(1440,810)
	name="ContactReview120"
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	UI.panel(self,Rect2(Vector2.ZERO,size),Color(.025,.055,.045,.99))
	UI.label(self,"命中复盘",Vector2(64,42),36,UI.GOLD)
	UI.label(self,"箭头表示来枪方向，白环标出枪尖首次接触的位置。每次出枪只结算一次接触。",Vector2(64,94),18,UI.MUTED,1310)
	for side in range(2):
		for event in contacts:
			if event.get("type","hit")=="hit" and int(event.get("attacker",-1))==side:choices[side].append(event)
		selected[side]=maxi(0,choices[side].size()-1)
		var card=UI.panel(self,Rect2(64+side*672,146,640,444))
		cards.append(card)
		UI.label(card,"我方攻击" if side==0 else "对手攻击",Vector2(22,18),26,UI.INK)
		var picker=OptionButton.new()
		picker.position=Vector2(348,18);picker.size=Vector2(270,40)
		for event in choices[side]:picker.add_item("第 %d 轮 · %s" % [int(event.get("pass",1)),Cues.contact_name(event)])
		if choices[side].is_empty():picker.add_item("未接触骑手或盾牌")
		picker.disabled=choices[side].is_empty();picker.selected=selected[side]
		var which=side
		picker.item_selected.connect(func(index):selected[which]=index;_refresh_card(which))
		card.add_child(picker)
		if not picker.disabled:round_pickers.append(picker)
		var diagram=ContactDiagram.new();diagram.position=Vector2(10,88);diagram.size=Vector2(260,272)
		diagram.mouse_filter=Control.MOUSE_FILTER_IGNORE
		diagram.clip_contents=true
		card.add_child(diagram);diagrams.append(diagram)
		UI.label(card,"接触示意 · 实际判定位置",Vector2(18,74),14,UI.MUTED,250)
		explanations.append(UI.label(card,"",Vector2(284,92),21,UI.INK,334))
		actions.append(UI.label(card,"",Vector2(284,230),18,UI.GOLD,334))
		equipment_labels.append(UI.label(card,"",Vector2(22,365),17,UI.MUTED,590))
		_refresh_card(side)
	UI.label(self,Report.review_cause120(contacts,mode),Vector2(64,612),17,UI.INK,1310)
	var practice=UI.button(self,"专项练习：实击与格挡",Rect2(64,709,640,59),func():practice_requested.emit(),true)
	var close_button=UI.button(self,"返回对局结果",Rect2(736,709,640,59),func():closed.emit())
	UI.focus_actions(round_pickers+[practice,close_button])

func _refresh_card(side:int)->void:
	if choices[side].is_empty():
		explanations[side].text="本场没有记录到这位骑手的枪尖接触。"
		actions[side].text="瞄准提示显示当前枪线；实际接触前，骑手、盾牌和枪都还会移动。"
		return
	var event:Dictionary=choices[side][selected[side]]
	diagrams[side].show_event(event)
	explanations[side].text=Feedback.explanation(event)
	actions[side].text=Feedback.next_attempt(event) if side==0 else "观察对手枪尖，提前移盾并前倾稳坐。盾挡住来枪，冲力仍会传给身体。"
	var weapon="这杆枪已断裂" if event.get("broke",false) else "这杆枪尚未断裂"
	var shield=""
	if event.get("zone","")=="shield":
		var loss=maxf(0,float(event.get("shield_before",0))-float(event.get("shield_after",0)))
		shield=" · 盾牌已被击破" if event.get("shield_broke",false) else (" · 盾已受损" if loss>0 else " · 盾牌仍在")
	equipment_labels[side].text=weapon+shield+("\n竞技场下一轮双方换新枪；盾牌不会恢复。" if mode=="arena" else "\n实战断枪跨轮保留，只能使用残柄。")
