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
var defence_line153=-1
var choices=[[],[]]
var selected=[0,0]
var cards=[]
var diagrams=[]
var explanations=[]
var actions=[]
var equipment_labels=[]
var timing157=[]
var round_pickers=[]
var pace155:Array=[]
var pace_panel155:Control
var contact_nodes155:Array=[]
var toggle155:Button
var actions155:Array=[]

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
		var incoming=Vector2(data.get("shield_axis154",data.get("incoming",Vector2.RIGHT))).normalized()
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
			if event.get("zone")=="shield" and data.has("shield_axis154"):
				# Clip to the face. A dotted projection is not a second hit.
				var start=mapping*entry
				var span=project_line154(start,incoming,points)
				if span>8.0:
					var along=start+incoming*span
					draw_line(start,along,Color("362e1b"),4.0)
					draw_dashed_line(start,along,Color("ffdb6d"),2.5,5.0)
					var normal=Vector2(-incoming.y,incoming.x)
					var gap=(center-start).dot(normal)
					if absf(gap)<14.0:
						label_at+=normal*((15.0 if gap>=0.0 else -15.0)-gap)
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

	static func project_line154(start:Vector2,direction:Vector2,closed:PackedVector2Array)->float:
		var axis=direction.normalized()
		var span=0.0
		for i in range(1,closed.size()):
			var crossing=Geometry2D.segment_intersects_segment(start-axis*2.0,start+axis*512.0,closed[i-1],closed[i])
			if crossing is Vector2:span=maxf(span,(crossing-start).dot(axis))
		return span

	func _caption(center:Vector2, caption:String)->void:
		var english=UI.Lingo.english
		caption=UI.Lingo.say(caption)
		var font=UI.theme().default_font
		var column=70 if english else 30
		var baseline=center+Vector2(-column*.5,6)
		draw_string_outline(font,baseline,caption,HORIZONTAL_ALIGNMENT_CENTER,column,17,3,Color("202820"))
		draw_string(font,baseline,caption,HORIZONTAL_ALIGNMENT_CENTER,column,17,Color("fff3d6"))

func _ready()->void:
	size=Vector2(1440,810)
	name="ContactReview120"
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	UI.panel(self,Rect2(Vector2.ZERO,size),Color(.025,.055,.045,.99))
	var header=UI.label(self,"命中复盘",Vector2(64,42),36,UI.GOLD)
	var legend=UI.label(self,"白环标记枪尖首次接触，金色虚线标记冲击方向。接触时间从该轮起跑算起。",Vector2(64,94),18,UI.MUTED,1310)
	for side in range(2):
		for event in contacts:
			if event.get("type","hit")=="hit" and int(event.get("attacker",-1))==side:choices[side].append(event)
		selected[side]=maxi(0,choices[side].size()-1)
		var card=UI.panel(self,Rect2(64+side*672,146,640,444))
		cards.append(card)
		if defence_line153>=0 and side==0:
			_defence_card153(card)
			diagrams.append(null)
			explanations.append(null)
			actions.append(null)
			equipment_labels.append(null)
			timing157.append(null)
			continue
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
		timing157.append(UI.label(card,"",Vector2(22,332),18,Color("a9ccbb"),598))
		equipment_labels.append(UI.label(card,"",Vector2(22,373),17,UI.MUTED,590))
		_refresh_card(side)
	var note="专项练习只接一枪。重试保留相同的装备、来枪与冲速。" if defence_line153>=0 else Report.review_cause120(contacts,mode)
	var note_label=UI.label(self,note,Vector2(64,612),17,UI.INK,1310)
	var practice=UI.button(self,"重试同一枪" if defence_line153>=0 else "专项练习：实击与格挡",Rect2(64,709,640,59),func():practice_requested.emit(),true)
	var close_button=UI.button(self,"返回对局结果",Rect2(736,709,640,59),func():closed.emit())
	var buttons=[practice,close_button]
	if pace155.size()==2 and not pace155[0].is_empty():
		var toggle=UI.button(self,"马力复盘",Rect2(1146,42,228,58),_toggle_pace155)
		contact_nodes155=[header,legend,note_label]+cards
		toggle155=toggle
		buttons.push_front(toggle)
		pace_panel155=Control.new()
		pace_panel155.size=Vector2(1440,691)
		pace_panel155.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(pace_panel155)
		pace_panel155.hide()
		# Leave the active toggle above the two page headings.
		move_child(toggle,-1)
	actions155=buttons
	UI.focus_actions(round_pickers+buttons)

func _toggle_pace155()->void:
	var show_pace=not pace_panel155.visible
	if show_pace and pace_panel155.get_child_count()==0:_draw_pace155()
	for item in contact_nodes155:item.visible=not show_pace
	pace_panel155.visible=show_pace
	toggle155.text="命中复盘" if show_pace else "马力复盘"
	UI.focus_actions(actions155 if show_pace else round_pickers+actions155,0 if show_pace else round_pickers.size())

func _draw_pace155()->void:
	var ledger=preload("res://scripts/core/pace_ledger155.gd")
	UI.label(pace_panel155,"马力复盘",Vector2(64,42),36,UI.GOLD)
	UI.label(pace_panel155,"交锋取首次接触或交错时刻。提前提速可展开步幅，马力低于 %d 时会限制冲速。"%int(ledger.Horse.TIRED),Vector2(64,94),18,UI.MUTED)
	for side in 2:
		var rows:Array=pace155[side]
		if rows.is_empty():continue
		var card=UI.panel(pace_panel155,Rect2(64+side*672,146,640,444))
		var kit:Dictionary=rows[0]
		UI.label(card,"我方坐骑" if side==0 else "对手坐骑",Vector2(24,21),26,UI.INK)
		UI.label(card,"负重 %.1f / 承载 %.1f kg"%[kit.load,kit.capacity],Vector2(308,26),19,UI.GOLD if kit.load<=kit.capacity else Color("ef956b"))
		var cols=[22,110,208,309,418,515]
		var names=["轮次","起跑","交锋","轮末","催马","交锋速度"]
		for j in cols.size():UI.label(card,names[j],Vector2(cols[j],82),18,UI.MUTED)
		var row_step=96 if rows.size()<=3 else 65
		for j in rows.size():
			var r:Dictionary=rows[j]
			var y=119+j*row_step
			UI.separator(card,Vector2(22,y-8),595)
			var sampled=r.point!=""
			var tired=sampled and r.reserve<ledger.Horse.TIRED
			var ink=Color("f4a074") if tired else UI.GOLD
			var start_points=floori(r.start)
			var end_points=floori(r.finish)
			var rest_points=start_points-floori(rows[j-1].finish) if j>0 else 0
			var regain=roundi(r.recovered)
			# Keep the integer identity exact. A value of 37.8 must never
			# display as a fresh 38 beside a reduced gallop ceiling.
			var cost=start_points+regain-end_points
			if cost<0:regain-=cost;cost=0
			var values=["第%d轮"%int(r.number),str(start_points),str(floori(r.reserve)) if sampled else "—",str(end_points),"%.1f 秒"%r.urged,str(roundi(r.speed)) if sampled else "—"]
			for k in cols.size():UI.label(card,values[k],Vector2(cols[k],y),21,ink if k in [2,5] else UI.INK)
			var cap="未交锋"
			if sampled:
				var cause="疲劳" if ledger.Horse.gallop_ceiling(r.reserve)<ledger.Horse.stride_ceiling(r.stride) else ("步幅" if r.stride<ledger.Horse.STRIDE_READY else "全速")
				cap="步幅已展开" if cause=="全速" else "%s上限 %d%%"%[cause,floori(100*r.ceiling)]
			var reason="轮间 +%d    途中恢复 +%d    消耗 −%d    %s   %s"%[rest_points,regain,cost,r.point,cap]
			var start=r.get("first_spur157",-1.0)
			if start>=0.0:reason+="   首次催马 %.1f 秒"%start
			UI.label(card,reason,Vector2(22,y+(40 if row_step>65 else 30)),17 if row_step>65 else 15,UI.MUTED)
	UI.label(pace_panel155,ledger.advice(pace155[0]) if defence_line153<0 else "本项练习自动催马。双方使用固定借装，重试时马力恢复至满值。",Vector2(64,610),21,UI.GOLD,1300)
	UI.label(pace_panel155,"首次催马从起跑时计时。催马按整轮累计，交锋速度单位为像素／秒。",Vector2(64,653),17,UI.MUTED)


func _defence_card153(card:Control)->void:
	var strike=preload("res://scripts/ui/combat_status098.gd").history_hit139(contacts,1,1)
	var fallen=contacts.any(func(e):return e.get("type","")=="unseat" and int(e.get("defender",-1))==0)
	var summary=preload("res://scripts/core/shield_support153.gd").outcome(strike,{"player_unseated":fallen})
	UI.label(card,"防守复盘",Vector2(24,20),26,UI.INK)
	UI.label(card,"失去鞍位" if fallen else ("守住鞍位" if strike.get("zone","")=="shield" and not strike.get("ko",false) else "未完成格挡"),Vector2(24,95),32,UI.GOLD)
	UI.label(card,summary,Vector2(24,168),21,UI.INK,585)
	if not strike.is_empty():
		UI.separator(card,Vector2(24,300),580)
		var damage=roundi(float(strike.get("damage",0)))
		var loss=roundi(maxf(0,float(strike.get("shield_before",0))-float(strike.get("shield_after",0))))
		UI.label(card,"生命损失 %d　·　盾牌耐久损失 %d"%[damage,loss],Vector2(24,337),20,UI.MUTED,585)

# Read the selected contact only. Both cards can show different rounds.
func _timing157(side:int,event:Dictionary)->Dictionary:
	if pace155.size()!=2:return {}
	var number=int(event.get("pass",1))
	for row in pace155[side]:
		if row.number!=number:continue
		var hit:Dictionary=row.get("hit157",{})
		if hit.get("zone","")!=event.get("zone",""):return {}
		return hit
	return {}

static func _guard157(hit:Dictionary)->String:
	if not hit.intact:return "守方无盾"
	if absf(hit.rate)>.10:return "守方抬盾中" if hit.rate>0 else "守方降盾中"
	if hit.guard>.715:return "守方高盾"
	return "守方低盾" if hit.guard<.215 else "守方中盾"

func _refresh_card(side:int)->void:
	if choices[side].is_empty():
		explanations[side].text="本场没有记录到这位骑手的枪尖接触。"
		actions[side].text="瞄准提示显示当前枪线；实际接触前，骑手、盾牌和枪都还会移动。"
		return
	var event:Dictionary=choices[side][selected[side]]
	diagrams[side].show_event(event)
	explanations[side].text=Feedback.explanation(event)
	actions[side].text=Feedback.next_attempt(event) if side==0 else "观察对手枪尖，提前移盾并前倾稳坐。盾挡住来枪，冲力仍会传给身体。"
	if side==1 and event.get("zone","")=="shield":
		var actual=preload("res://scripts/ui/combat_status098.gd").history_hit139(contacts,side,int(event.get("pass",1)))
		if actual.get("unseated",false) and not actual.get("shield_broke",false) and float(actual.get("rear_load153",0.0))>.35:
			explanations[side].text="盾牌挡住了枪尖。接触时躯干仍在后仰，冲击使骑手失去支撑。"
			actions[side].text="白环落在盾的轮廓上。区分盾心和盾缘，要看冲击线离盾心有多远。"
		elif float(event.get("guard_loss153",0.0))>.06:
			actions[side].text="接触时盾臂疲劳，盾牌仍在移动。提前结束换防能减轻冲击。"
	var hit=_timing157(side,event)
	timing157[side].text=""
	if not hit.is_empty():
		var posture="调枪中" if hit.adjust else ("持枪未稳" if hit.stable<.65 else "枪线稳定")
		var order="接触"
		for opposite in pace155[1-side]:
			if opposite.number!=event.get("pass",1) or not opposite.has("hit157"):continue
			order="先接触" if hit.time<opposite.hit157.time else "后接触"
			if hit.simultaneous:order="同时接触"
			break
		timing157[side].text="%s  %.2f 秒   ·   %s   ·   %s"%[order,hit.time,posture,_guard157(hit)]
		if defence_line153<0:
			if side==1 and hit.intact and event.zone!="shield" and absf(hit.rate)>.10:
				actions[side].text="来枪到达时仍在换防。下次提前移盾，留出架稳的时间。"
			elif side==0 and hit.adjust and hit.stable<.65 and not event.get("attacker_lance_broken_before",false):
				actions[side].text="接触时仍在调枪，支撑不足。试着提前选定落点，最后只做小幅修正。"
			if side==1 and not hit.intact:
				actions[side].text="接枪时已无盾可用。观察来枪高度，提前俯仰避开枪线。"
			elif side==0 and not hit.get("own_shield",true) and event.zone!="shield" and not event.get("glanced",false) and hit.stable>=.65:
				actions[side].text="本轮已无盾可用。尽早定下枪线，留出俯仰避枪的时间。"
	var weapon="本枪折断" if event.get("broke",false) else "骑枪未断"
	if event.get("attacker_lance_broken_before",false):
		weapon="残枪出击"
		if side==0:actions[side].text="残枪较短。提前选定暴露部位，接近时再前倾出击。"
	var shield=""
	if event.get("zone","")=="shield":
		var loss=maxf(0,float(event.get("shield_before",0))-float(event.get("shield_after",0)))
		shield=" · 盾牌已被击破" if event.get("shield_broke",false) else (" · 盾已受损" if loss>0 else " · 盾牌仍在")
	if defence_line153>=0:
		equipment_labels[side].text=weapon+shield
		return
	equipment_labels[side].text=weapon+shield+("\n竞技场下一轮双方换新枪；盾牌不会恢复。" if mode=="arena" else "\n实战断枪跨轮保留，只能使用残柄。")
