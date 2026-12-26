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
	var told = "击败过的骑手会回来找你。他们记得你上次的枪线和盾位。" if notice.is_empty() else notice
	UI.label(screen,told,Vector2(250,113),18 if notice.is_empty() else 21,UI.MUTED if notice.is_empty() else Color("efb566"),900).name = "RivalNotice161"
	UI.button(screen,"返回营地",Rect2(1208,98,175,54),main.show_home)
	var open = Rivals.numbers().filter(func(n):return Rivals.unlocked(profile,n))
	if main.rival_selected160 not in open: main.rival_selected160 = open[0] if not open.is_empty() else 0
	# LEVEL-167: twenty-one riders. The register scrolls; the page does not.
	var scroll = ScrollContainer.new()
	scroll.name = "RivalScroll167"
	scroll.position = Vector2(60,170)
	scroll.size = Vector2(664,598)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	screen.add_child(scroll)
	var roll = Control.new()
	roll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(roll)
	var i = 0
	for value in Rivals.numbers():
		var number: int = value
		_card(main,state,number,Rect2((i%2)*324,(i/2)*122,312,110),number in open,roll)
		i += 1
	roll.custom_minimum_size = Vector2(640,ceili(i*.5)*122-12)
	var row = open.find(main.rival_selected160)/2
	if row>3: scroll.set_deferred("scroll_vertical",(row-3)*122)
	var panel = UI.sheet(screen,Rect2(740,170,643,598))
	if main.rival_selected160==0:
		UI.label(panel,"通过第 %d 关，第一位宿敌就会登场。" % Rivals.numbers()[0],Vector2(30,30),22,UI.INK,580)
		return
	_detail(main,state,panel,main.rival_selected160)

static func _card(main, state, number: int, rect: Rect2, open: bool, parent: Control) -> void:
	var entry = Rivals.record(state.profile,number)
	var chosen = open and number==main.rival_selected160
	var card = UI.panel(parent,rect,Color(.10,.16,.12,.96) if chosen else Color(.045,.085,.065,.94))
	card.add_theme_stylebox_override("panel",UI.Surface.make("crest",Color("4a2520") if chosen else (Color("1a2c24") if open else Color("141c19")),UI.GOLD,0))
	var pick = UI.button(card,"",Rect2(Vector2.ZERO,rect.size),func():
		if number!=main.rival_selected160: main.show_rivals160(number))
	pick.name = "Rival%d" % number
	pick.disabled = not open
	for visual in ["normal","hover","pressed","disabled","focus"]:
		var active = visual in ["hover","pressed","focus"]
		var style = UI.Surface.make("crest",Color.TRANSPARENT,UI.GOLD if chosen or active else Color("6b6544"),3 if chosen else (2 if active else 1))
		pick.add_theme_stylebox_override(visual,style)
	if not open:
		pick.focus_mode = Control.FOCUS_NONE
		UI.label(card,"？？？",Vector2(18,18),21,UI.MUTED)
		UI.label(card,"通过第 %d 关后登场" % number,Vector2(18,62),16,UI.MUTED,280)
		return
	var level = Campaign.level(state.items,number)
	UI.label(card,str(level.opponent).trim_prefix("冠军 "),Vector2(18,12),21,UI.GOLD,280)
	UI.label(card,str(Rivals.RIVALS[number].title),Vector2(18,45),16,UI.INK,280)
	UI.label(card,("已折服" if Rivals.settled(entry) else Rivals.STAGE_NAMES[Rivals.stage(entry)])+"　%d 胜 %d 负" % [entry.wins,entry.losses],Vector2(18,75),16,Color("9bd28a") if Rivals.settled(entry) else UI.MUTED,170)
	var note = "扣着你的装备" if entry.held!="" else ("信物已到手" if Rivals.has_trophy(state.profile,number) else "")
	if not note.is_empty(): UI.label(card,note,Vector2(190,75),16,Color("efb566") if entry.held!="" else UI.GOLD,115)

static func _detail(main, state, panel: Panel, number: int) -> void:
	var entry = Rivals.record(state.profile,number)
	var level = Rivals.encounter(state.items,state.profile,number)
	UI.label(panel,str(level.opponent),Vector2(30,22),32,UI.INK,580)
	UI.label(panel,"%s　·　来自%s　·　%s" % [level.archetype_name,level.region,"已折服" if Rivals.settled(entry) else Rivals.STAGE_NAMES[Rivals.stage(entry)]],Vector2(30,72),18,UI.GOLD,580)
	if level.has("rules167"):
		# Two short lines beside the name; the longest pair of rules still fits.
		var head = UI.label(panel,"本场规矩",Vector2(313,20),15,UI.GOLD,300)
		var house = UI.label(panel,Campaign.Rules.shorts(level.rules167),Vector2(313,42),17,Color("efb566"),300)
		house.name = "RivalRule167"
		for line in [head,house]: line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.separator(panel,Vector2(30,108),583)
	var rows = [["习惯",str(Rivals.RIVALS[number].habit)],["记忆",Rivals.memory_text(entry)],["对策",Rivals.advice(entry)]]
	if rows[2][1].is_empty(): rows[2][1] = "按他的习惯准备盾位，再找露出的部位。"
	var kit = PackedStringArray()
	for slot in Rivals.STAKE_SLOTS:
		var item = Catalogue.find(state.items,str(level.equipment.get(slot,"")))
		if not item.is_empty(): kit.append(Rivals.short_name(item))
	rows.append(["行装"," / ".join(kit)])
	var y = [120,152,184,238]
	for i in range(rows.size()):
		UI.label(panel,rows[i][0],Vector2(30,y[i]),16,UI.GOLD)
		var text = UI.label(panel,rows[i][1],Vector2(100,y[i]-1),18 if i<3 else 16,UI.INK if i<3 else UI.MUTED,516)
		if i==1: text.name = "RivalMemory160"
	var growth = "三胜折服他，每胜一次他会更强" if not Rivals.settled(entry) else "他已心服口服，仍愿陪你再骑"
	UI.label(panel,"获胜 +%d 银币%s　·　%s" % [Rivals.coins(number,entry)," +1 声望" if Rivals.renown(entry)>0 else "",growth],Vector2(30,294),17,UI.GOLD,583)
	UI.separator(panel,Vector2(30,328),583)
	_stakes(main,state,panel,number,entry)
	var staked = not main.rival_stake161.is_empty()
	var go = UI.button(panel,"押注应战" if staked else ("夺回装备" if entry.held!="" else "应战"),Rect2(30,516,370,60),func():main.fight_rival160(number,main.rival_stake161),true)
	go.name = "FightRival160"
	go.add_theme_font_size_override("font_size",24)
	UI.button(panel,"调整装备",Rect2(418,516,195,60),main.show_armory)
	main._queue_opponent_assets(Catalogue.stats(state.items,level.equipment))

## WAGER-161. Both outcomes are spelled out before the player commits.
static func _stakes(main, state, panel: Panel, number: int, entry: Dictionary) -> void:
	var profile: Dictionary = state.profile
	var prize = Rivals.trophy(state.items,number)
	if entry.held!="":
		var piece = Catalogue.find(state.items,entry.held)
		var price = Rivals.ransom(profile.owned,piece)
		UI.label(panel,"你的「%s」在他手里" % Rivals.short_name(piece),Vector2(30,344),20,Color("efb566"),583)
		UI.label(panel,"赢他一场就能拿回，也可以花钱赎回。拿回之前他不再接受赌注。",Vector2(30,378),17,UI.INK,583)
		var pay = UI.button(panel,"赎回 · %d 银币" % price,Rect2(30,424,260,48),func():
			var said = state.ransom161(number)
			main.show_rivals160(number,said))
		pay.name = "Ransom161"
		pay.disabled = int(profile.coins)<price
		return
	if Rivals.has_trophy(profile,number):
		UI.label(panel,"信物「%s」已归你" % prize.name,Vector2(30,344),20,UI.GOLD,583)
		UI.label(panel,"%s。可在军械库换上。" % Rivals.Spoils.TROPHIES[number].trait,Vector2(30,378),17,UI.INK,583)
		return
	UI.label(panel,"他的信物「%s」" % prize.name,Vector2(30,340),20,UI.GOLD,270)
	UI.label(panel,str(Rivals.Spoils.TROPHIES[number].trait),Vector2(300,343),17,UI.INK,313)
	var need = Rivals.stake_value(state.items,number)
	var names = {"":"不押","coins":"%d 银币" % need,"armor":"胸甲","helmet":"头盔","shield":"盾牌","lance":"骑枪","horse":"坐骑"}
	var x = 30
	for value in names:
		var choice: String = value
		var width = 104 if choice=="coins" else 73
		var allowed = choice.is_empty() or not Rivals.wager(state.items,profile,number,choice).is_empty()
		var pick = UI.button(panel,names[choice],Rect2(x,376,width,44),func():
			main.rival_stake161 = choice
			main.show_rivals160(number),main.rival_stake161==choice)
		pick.name = "Stake_"+("none" if choice.is_empty() else choice)
		pick.disabled = not allowed
		pick.add_theme_font_size_override("font_size",16)
		x += width+7
	var bet = Rivals.wager(state.items,profile,number,main.rival_stake161)
	var words = "想赢信物，就押 %d 银币，或押一件正在用、至少值 %d 银币的装备。他会带着信物上场。" % [need,need]
	if not bet.is_empty():
		words = "赢：得到「%s」，赌注归还。　输：%s" % [prize.name,"失去 %d 银币，不退。" % need if bet.kind=="coins" else "%s归他，赢回来或花 %d 银币赎回。" % [Rivals.wager_name(state.items,bet),Rivals.ransom(profile.owned,Catalogue.find(state.items,bet.item))]]
	UI.label(panel,words,Vector2(30,432),17,Color("efb566") if not bet.is_empty() else UI.MUTED,583).name = "StakeTerms161"
