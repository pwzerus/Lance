extends RefCounted
## RIVAL-160 register. States what a rival saw, never his next exact target.
const UI = preload("res://scripts/ui/ui_factory.gd")
const Rivals = preload("res://scripts/core/rivals160.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")

static func render(main, state, notice: String) -> void:
	var screen = main.screen
	var profile: Dictionary = state.profile
	UI.label(screen,"宿敌名册",Vector2(60,98),36,UI.INK)
	UI.label(screen,"击败过的骑手会回来找你。他们记得你上次的枪线和盾位。",Vector2(250,115),18,UI.MUTED,900)
	UI.button(screen,"返回营地",Rect2(1208,98,175,54),main.show_home)
	var open = Rivals.numbers().filter(func(n):return Rivals.unlocked(profile,n))
	if main.rival_selected160 not in open: main.rival_selected160 = open[0] if not open.is_empty() else 0
	var i = 0
	for value in Rivals.numbers():
		var number: int = value
		_card(main,state,number,Rect2(60+(i%2)*330,170+(i/2)*122,316,110),number in open)
		i += 1
	var panel = UI.panel(screen,Rect2(740,170,643,598),Color(.045,.085,.065,.98))
	if main.rival_selected160==0:
		UI.label(panel,"通过第 4 关，第一位宿敌就会登场。",Vector2(30,30),22,UI.INK,580)
		return
	_detail(main,state,panel,main.rival_selected160)
	if not notice.is_empty(): UI.label(screen,notice,Vector2(64,782),14,Color("efb566"),1300)

static func _card(main, state, number: int, rect: Rect2, open: bool) -> void:
	var entry = Rivals.record(state.profile,number)
	var chosen = open and number==main.rival_selected160
	var card = UI.panel(main.screen,rect,Color(.10,.16,.12,.96) if chosen else Color(.045,.085,.065,.94))
	var pick = UI.button(card,"",Rect2(Vector2.ZERO,rect.size),func():
		if number!=main.rival_selected160: main.show_rivals160(number))
	pick.name = "Rival%d" % number
	pick.disabled = not open
	for visual in ["normal","hover","pressed","disabled","focus"]:
		var active = visual in ["hover","pressed","focus"]
		var style = UI.box(Color.TRANSPARENT,UI.GOLD if chosen or active else Color("566047"))
		style.set_border_width_all(3 if chosen else (2 if active else 1))
		pick.add_theme_stylebox_override(visual,style)
	if not open:
		pick.focus_mode = Control.FOCUS_NONE
		UI.label(card,"？？？",Vector2(18,18),21,UI.MUTED)
		UI.label(card,"通过第 %d 关后登场" % number,Vector2(18,62),16,UI.MUTED,280)
		return
	var level = Campaign.level(state.items,number)
	UI.label(card,str(level.opponent).trim_prefix("冠军 "),Vector2(18,12),21,UI.GOLD,280)
	UI.label(card,str(Rivals.RIVALS[number].title),Vector2(18,45),16,UI.INK,280)
	UI.label(card,("已折服" if Rivals.settled(entry) else Rivals.STAGE_NAMES[Rivals.stage(entry)])+"　%d 胜 %d 负" % [entry.wins,entry.losses],Vector2(18,75),16,Color("9bd28a") if Rivals.settled(entry) else UI.MUTED,280)

static func _detail(main, state, panel: Panel, number: int) -> void:
	var entry = Rivals.record(state.profile,number)
	var level = Rivals.encounter(state.items,state.profile,number)
	UI.label(panel,str(level.opponent),Vector2(30,22),32,UI.INK,580)
	UI.label(panel,"%s　·　来自%s　·　%s" % [level.archetype_name,level.region,"已折服" if Rivals.settled(entry) else Rivals.STAGE_NAMES[Rivals.stage(entry)]],Vector2(30,72),18,UI.GOLD,580)
	UI.separator(panel,Vector2(30,108),583)
	UI.label(panel,"习惯",Vector2(30,126),16,UI.GOLD)
	UI.label(panel,str(Rivals.RIVALS[number].habit),Vector2(100,122),20,UI.INK,510)
	UI.label(panel,"记忆",Vector2(30,182),16,UI.GOLD)
	UI.label(panel,Rivals.memory_text(entry),Vector2(100,178),20,UI.INK,510).name = "RivalMemory160"
	UI.label(panel,"对策",Vector2(30,252),16,UI.GOLD)
	var tip = Rivals.advice(entry)
	UI.label(panel,tip if not tip.is_empty() else "按他的习惯准备盾位，再找露出的部位。",Vector2(100,248),20,UI.INK,510)
	var kit = PackedStringArray()
	for slot in ["armor","helmet","shield","lance","horse"]:
		var item = Catalogue.find(state.items,str(level.equipment.get(slot,"")))
		if not item.is_empty(): kit.append(str(item.name).split(" · ")[-1])
	UI.label(panel,"装备",Vector2(30,326),16,UI.GOLD)
	UI.label(panel," / ".join(kit),Vector2(100,324),17,UI.MUTED,510)
	var growth = "三次取胜即可折服他。每输给你一次，他会换更好的装备，反应也更快。" if not Rivals.settled(entry) else "他已心服口服，仍愿意陪你再骑一场。"
	UI.label(panel,growth,Vector2(30,396),17,UI.MUTED,580)
	UI.label(panel,"获胜 +%d 银币%s" % [Rivals.coins(number,entry)," +1 声望" if Rivals.renown(entry)>0 else ""],Vector2(30,454),20,UI.GOLD,580)
	var go = UI.button(panel,"应战",Rect2(30,504,370,68),func():main.fight_rival160(number),true)
	go.name = "FightRival160"
	go.add_theme_font_size_override("font_size",26)
	UI.button(panel,"调整装备",Rect2(418,504,195,68),main.show_armory)
	main._queue_opponent_assets(Catalogue.stats(state.items,level.equipment))
