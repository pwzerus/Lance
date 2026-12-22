extends RefCounted
## The live preview uses a copy of Catalogue.stats. No temporary equip or
## credit transaction is needed to try either branch in the practice arena.
const UI=preload("res://scripts/ui/ui_factory.gd")
const Kits=preload("res://scripts/core/outfit143.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const TITLES={
	"courier":"林地信使",
	"dyer":"河港行商",
	"scout":"边境巡骑",
	"scale":"山隘卫骑",
	"falcon":"赤隼卫队",
	"dawn":"晨星重骑",
	"ride":"褐色骑乘马","padded":"绗缝防具","light":"轻装行旅","leather":"牧人皮装"}
const HINTS={
	"courier":"轻披肩配信囊，负重低，胸腹缺少硬衬。",
	"dyer":"围裙内衬薄革，头巾保留完整视野。",
	"scout":"短锁甲减轻负重，阔檐盔露出下颌。",
	"scale":"密排鳞片加强胸腹，护鼻盔略收视野。",
	"falcon":"铆钉甲片护身，开面盔便于观察来枪。",
	"dawn":"闭面盔与沟槽重甲防护高，消耗马力较快。",
	"ride":"保留现有衣甲。留意鞍上稳定与冲速的变化。",
	"padded":"厚衬护住头胸，骑久了更费马力。",
	"light":"轻便省力，正面受击时防护有限。",
	"leather":"双扣皮背心搭配风帽，保留轻便布袖。"
}
const KEYS=["ride","padded","light","leather"]

const GROUPS158=[KEYS,["courier","dyer"],["scout","scale"],["falcon","dawn"]]
const LABELS158=["起步行装","平民","骑兵","进阶"]

static func _action(parent: Control, id: String, text: String, box: Rect2, callback: Callable, primary=false) -> Button:
	var b=UI.button(parent,text,box,callback,primary)
	b.name=id
	b.add_theme_font_size_override("font_size",25)
	return b

static func _tab(main, key: String, index: int, current: String) -> void:
	var b=_action(main.screen,"Look143_"+key,TITLES[key],Rect2(64+322*(index%2),175+98*floori(index*.5),308,94),
		func():main.show_outfit143(key),current==key)
	b.disabled=false
	b.set_meta("chosen",current==key)

static func _figures(panel: Control, offer: Dictionary) -> void:
	var mount=offer.key=="ride"
	var old=Kits.numbers(offer.before,mount)
	var new=Kits.numbers(offer.after,mount)
	var names=["鞍上稳定倍率","耐力倍率"] if mount else ["头部防护","胸腹防护"]
	names.append_array(["满耐力速度倍率","全速耐力消耗 / 秒"])
	UI.label(panel,"出战属性",Vector2(26,17),20,UI.GOLD)
	UI.label(panel,"当前",Vector2(285,17),20,UI.MUTED)
	UI.label(panel,"试装后",Vector2(465,17),20,UI.GOLD)
	UI.separator(panel,Vector2(25,57),580)
	for i in 4:
		var y=73+54*i
		var category=names[i]
		UI.label(panel,category,Vector2(26,y),23,UI.INK)
		var format="×%.2f" if mount and i<2 else ["%d","%d","×%.3f","%.1f"][i]
		UI.label(panel,format%old[i],Vector2(285,y),24,UI.MUTED)
		var changed= (format%new[i])!=(format%old[i])
		var benefit= new[i]<old[i] if i==3 else new[i]>old[i]
		var marker=("↑" if new[i]>old[i] else "↓") if changed else "—"
		var tint=(Color("a3dba1") if benefit else Color("f4ab79")) if changed else UI.INK
		UI.label(panel,marker,Vector2(408,y),22,tint)
		UI.label(panel,format%new[i],Vector2(465,y),24,tint).name="Stat143_"+str(i)

static func render(main, state, offer: Dictionary, confirm: bool, notice: String) -> void:
	var root: Control=main.screen
	var stats: Dictionary=offer.after.duplicate()
	stats.appearance=state.player_stats().appearance
	var camp=preload("res://scripts/ui/home_camp.gd").new()
	camp.equipment=stats
	camp.banner_color=Catalogue.REGION_COLORS[int(state.profile.region)]
	root.add_child(camp)
	var key: String=offer.key
	for group in GROUPS158.size():
		var choices=GROUPS158[group]
		var first=choices[0]
		_action(root,"Group158_"+str(group),LABELS158[group],Rect2(64+160*group,77,150,94),
			func():main.show_outfit143(first),key in choices)
		if key not in choices:continue
		for i in choices.size():_tab(main,choices[i],i,key)
		if choices.size()==2:
			var info=UI.panel(root,Rect2(64,275,630,90))
			var weight=float(stats.helmet_kg)+float(stats.armor_kg)
			UI.label(info,"头盔与衣甲  %.1f kg      视野  %d%%" % [weight,roundi(stats.helmet_vision*100)],Vector2(24,9),23,UI.INK)
			var note="已购单件已扣除" if offer.missing.size()==1 else "可在军械库单件购买"
			if offer.locked:note="解锁后可单件购买"
			var cost="合计 %d 银币"%offer.price if offer.price>0 else "两件均已拥有"
			UI.label(info,"%s   ·   %s" % [cost,note],Vector2(24,48),19,UI.MUTED)
	_figures(UI.panel(root,Rect2(64,373,630,286)),offer)
	var card=UI.panel(root,Rect2(803,111,574,109),Color(.045,.085,.065,.94))
	UI.label(card,"  ·  ".join(offer.names),Vector2(20,10),26,UI.INK,538).name="KitNames143"
	UI.label(card,HINTS[key],Vector2(20,59),22,UI.MUTED,538)
	main._add_preview(Vector2(1070,584),1.13,stats)
	# Keep the live grip and shield in the same pose. Only the fitting
	# room uses a low guard so the chest and its trim remain visible.
	main.preview.fighter.guard=.04
	main.preview.fighter.guard_target=.04
	var price=int(offer.price)
	var purse=int(state.profile.coins)
	var gap=maxi(0,price-purse)
	var ready=bool(offer.same)
	var label="正在使用" if ready else ("免费换装" if price==0 else "购买并装备  %d"%price)
	var status="试骑免费，离场后恢复原装备。" if gap>0 else ("已拥有所选装备" if price==0 else "购入后剩余 %d 银币"%(purse-price))
	if gap>0:
		label="还差 %d 银币"%gap
		var target:int=main.next_number143()
		if target>0:
			var campaign=preload("res://scripts/core/campaign.gd")
			status="第 %d 关首胜可得 %d 银币  ·  试骑免费" % [target,campaign.reward_coins(target,target%campaign.PER_CHAPTER==0)]
	if offer.locked:
		label="声望 %d 解锁" % offer.required
		status="当前声望 %d   ·   可免费试骑，离场后恢复原装备" % state.profile.renown
	if confirm:
		label="确认购买"
		status="花费 %d 银币，余额 %d → %d" % [price,purse,purse-price]
	if not notice.is_empty():status=notice
	var price_strip=UI.panel(root,Rect2(754,602,622,53),Color(.045,.085,.065,.96))
	UI.label(price_strip,status,Vector2(19,10),23,UI.GOLD,580).name="Price143"
	var back=_action(root,"Back143","取消" if confirm else "返回营地",Rect2(64,673,252,96),func():
		if confirm:main.show_outfit143(key)
		else:main.show_home())
	var next=_action(root,"Continue143","继续闯关",Rect2(330,673,252,96),func():main.next_outfit143())
	var trial=_action(root,"Trial143","免费试骑",Rect2(598,673,314,96),func():main.start_trial143(key))
	var order=_action(root,"Order143",label,Rect2(928,673,448,96),func():
		if main.screen!=root or not root.is_visible_in_tree():return
		if price>0 and not confirm:main.show_outfit143(key,true)
		else:main.confirm_outfit143(key,price),true)
	order.disabled=offer.locked or gap>0 or ready or state.profile_save_pending
	next.disabled=confirm
	trial.disabled=confirm
	if confirm:
		# Never let a rapid second tap on the original buy button spend coins.
		back.position.x=928
		back.size.x=448
		order.position.x=64
		order.size.x=252
		next.visible=false
		trial.visible=false
		var warning=UI.panel(root,Rect2(333,673,580,96))
		UI.label(warning,"确认购入并立即装备？",Vector2(21,10),23,UI.INK,535)
		var purchased: Array[String]=[]
		for id in offer.missing:purchased.append(Catalogue.find(state.items,id).name)
		UI.label(warning,"、".join(purchased),Vector2(21,49),23,UI.GOLD,535)
		back.grab_focus()

static func finish(main, contacts: Array, result: Dictionary) -> void:
	var panel=UI.panel(main.screen,Rect2(164,90,1112,630),Color(.045,.085,.065,.98))
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var reference: bool=main.original143
	var current: Dictionary=main.trial_rows143[reference]
	var other: Dictionary=main.trial_rows143.get(not reference,{})
	var selected: String=TITLES[main.trial_key143]
	var outcome="平局" if result.winner==-1 else ("获胜" if result.winner==0 else "落败")
	UI.label(panel,"行装试骑   /   不计奖励",Vector2(42,26),23,UI.GOLD)
	UI.label(panel,"%s  ·  %s    %d : %d"%["原装备" if reference else selected,outcome,result.player_score,result.enemy_score],Vector2(42,68),36,UI.INK).name="ResultTitle"
	_action(panel,"TrialReview143","命中复盘",Rect2(785,28,284,96),func():main._show_contact_review120(contacts))
	UI.separator(panel,Vector2(42,152),1027)
	var columns=["装备","轮数","峰速","接敌速度","接敌耐力","剩余生命"]
	var offsets=[42,338,455,598,770,932]
	for i in columns.size():
		UI.label(panel,columns[i],Vector2(offsets[i],177),23,UI.MUTED)
	for original in [false,true]:
		if main.trial_same143 and original:break
		var record: Dictionary=main.trial_rows143.get(original,{})
		var now: bool=original==reference
		var labels=["原装备" if original else selected,"—","—","—","—","—"]
		if record.is_empty():labels[1]="待试"
		else:
			labels[1]=str(record.passes)
			labels[2]="×%.2f"%record.peak
			if record.approach>=0:
				labels[3]="×%.2f"%record.approach
				labels[4]=str(record.reserve)
			labels[5]=str(record.hp)
		if now:labels[0]+="  ·  本次"
		for i in labels.size():
			var field=UI.label(panel,labels[i],Vector2(offsets[i],308 if original else 235),26,UI.GOLD if now else UI.INK)
			if i==2 and now:main.result_rewards=field
	UI.separator(panel,Vector2(42,378),1027)
	var hint="对手与起始条件相同。换回原装备，再试一次。"
	if main.trial_same143:hint="试配与当前装备一致，可再次练习催马时机。"
	elif not other.is_empty():
		hint="两场轮数不同，剩余生命与耐力仅供参考。" if current.passes!=other.passes else "记录各自最近一次试骑。催马时机与格挡也会影响结果。"
	UI.label(panel,"接敌数据取自首轮交锋前，峰速取全场最高值。",Vector2(42,388),21,UI.MUTED,1027)
	if current.reserve==0 and (other.is_empty() or current.passes==other.passes):
		hint="首轮接敌前已耗尽耐力。下次稍晚催马，比较接敌速度。"
	main.result_progress=UI.label(panel,hint,Vector2(42,433),23,UI.GOLD,1027)
	_action(panel,"TrialRetry143","再试一次  R",Rect2(42,498,307,96),func():main.repeat_trial143(reference))
	if not main.trial_same143:
		_action(panel,"TrialCompare143","试骑所选装备" if reference else "试骑原装备",Rect2(368,498,368,96),func():main.repeat_trial143(not reference))
	_action(panel,"TrialReturn143","返回试配",Rect2(756,498,313,96),func():main.show_outfit143(main.trial_key143),true)
