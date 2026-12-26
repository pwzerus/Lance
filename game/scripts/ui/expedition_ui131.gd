extends RefCounted

const UI = preload("res://scripts/ui/ui_factory.gd")
const Journey = preload("res://scripts/core/expedition131.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Knacks = preload("res://scripts/core/knacks164.gd")
const EMBLEMS = {"last":"swords","hold":"helm","ride":"shoe","line":"lance","any":"star"}

static func render(main, state, notice: String) -> void:
	var parent = main.screen
	var run = state.profile.journey
	var mode = str(run.get("mode",main.journey_mode))
	UI.label(parent,Journey.MODES[mode],Vector2(64,104),38,UI.INK)
	UI.button(parent,"返回营地",Rect2(1208,105,175,48),main.show_home)
	if run.is_empty():
		lobby(main,state)
	else:
		var progress = int(run.wins)
		var count = "%d / 15 胜" % run.wins
		if mode=="endless":
			if run.stage!="ended" or progress%15!=0:
				progress %= 15
			else:
				progress = mini(15,progress)
			var base = int(run.wins)-progress
			count = "累计 %d 胜　·　第 %d–%d 关" % [run.wins,base+1,base+15]
		UI.label(parent,"%s　　剩余 %d 命　　远征银币 %d" % [count,run.lives,run.silver],Vector2(360,121),21,UI.GOLD)
		for i in range(15):
			var bar = ColorRect.new()
			bar.position = Vector2(64+i*88,181)
			bar.size = Vector2(79,9 if i%5==4 else 5)
			bar.color = UI.GOLD if i<progress else Color("45584a")
			parent.add_child(bar)
		match run.stage:
			"ready": briefing(main,state,run)
			"pick": rewards(main,run)
			"road": crossroads(main,state,run)
			"ended": summary(main,run)
		if run.stage!="ended":
			UI.button(parent,"放弃远征",Rect2(1208,723,174,46),func():confirm_end(main,run.turn))
			UI.button(parent,"查看行装 · %d 项增益" % run.cards.size(),Rect2(64,723,258,46),func():inventory(main,state,run))
	if not notice.is_empty(): UI.label(parent,notice,Vector2(366,734),18,Color("f6b584"),800)

static func card(parent, index: int, heading: String, title: String, detail: String) -> Panel:
	var panel = UI.sheet(parent,Rect2(64+index*445,284,425,340))
	UI.label(panel,heading,Vector2(26,23),16,UI.GOLD,370)
	UI.separator(panel,Vector2(26,60),372)
	UI.label(panel,title,Vector2(26,83),27,UI.INK,374)
	UI.label(panel,detail,Vector2(26,155),18,UI.MUTED,374)
	return panel

static func choice(main, panel, caption: String, key: String, turn: int) -> Button:
	var button = UI.button(panel,caption,Rect2(26,259,372,55),func():main.choose_journey(key,turn),true)
	button.name = "Choice_"+key
	return button

static func lobby(main,state) -> void:
	var parent = main.screen
	var i = 0
	for key in Journey.MODES:
		var mode = key
		UI.button(parent,Journey.MODES[key],Rect2(360+i*238,106,218,49),func():
			main.journey_mode = mode
			main.show_journey(),mode==main.journey_mode).name="Mode_"+mode
		i += 1
	var hint = "第五、十、十五胜需击败冠军。十五胜夺取桂冠纹盾，全程无败另获 300 银币和称号。"
	if main.journey_mode=="daily":
		hint = "每日共用对手与选项。至少一胜才结算银币，每天限领一次。按 UTC 日期重置。"
		if state.profile.records131.get("paid_day","")==Time.get_date_string_from_system(true): hint = "今日已结算，再次挑战可练习，不再发放银币。"
	elif main.journey_mode=="endless":
		hint = "三条命耗尽时结算。每五胜一位冠军，银币按前十五胜计。个人纪录　%d 胜" % state.profile.records131.get("best",0)
	UI.label(parent,hint,Vector2(66,210),21,UI.INK,1300)
	i = 0
	for key in Journey.KITS:
		var kit = Journey.KITS[key]
		var panel = card(parent,i,"出征行装",kit[0],kit[1])
		main._add_item_icon(panel,Catalogue.find(state.items,"eng_lance_"+key+"_0"),Vector2(250,70),Vector2(156,66))
		UI.label(panel,"三条命　·　150 远征银币",Vector2(26,201),17,UI.GOLD)
		choice(main,panel,"选择并出征",key,-1)
		i += 1
	UI.label(parent,"落败扣一命，平局重赛。每胜一场选择增益，再决定下一站。每次远征开放四个流派中的两个。行装与远征银币仅在本次远征有效。",Vector2(66,670),18,UI.MUTED,1300)

static func briefing(main,state,run: Dictionary) -> void:
	var level = Journey.encounter(state.items,run)
	var parent = main.screen
	var panel = UI.sheet(parent,Rect2(64,230,632,428))
	UI.label(panel,"第 %d 关　 / 　%s" % [level.number,level.archetype_name],Vector2(30,28),19,UI.GOLD,555)
	UI.label(panel,level.opponent,Vector2(30,78),32,UI.INK,562)
	UI.label(panel,Campaign.ai_label(level.ai),Vector2(30,151),18,UI.MUTED)
	UI.separator(panel,Vector2(30,199),564)
	UI.label(panel,level.hint,Vector2(30,222),19,UI.INK,565)
	var next = Journey.payout_for(run,state.profile.records131,run.wins+1)
	var forecast = "再胜一场，远征结算可获 %d 永久银币" % next
	if next==0: forecast="今日奖励已结算　·　练习挑战"
	elif run.mode=="endless" and run.wins>=15: forecast="结算奖励已达上限　·　%d 永久银币" % next
	elif run.mode!="endless" and run.wins==14 and run.losses==0: forecast+="（含不败奖励）"
	UI.label(panel,forecast,Vector2(30,296),16,UI.GOLD,565)
	UI.button(panel,"进入比武场",Rect2(30,335,572,59),main.fight_journey,true).name="FightJourney"
	var enemy = Catalogue.stats(state.items,level.equipment)
	enemy.appearance = level.appearance
	main._add_preview(Vector2(1010,601),1.14,enemy)
	UI.label(parent,"对手行装　·　"+level.region,Vector2(878,643),18,UI.GOLD,480)

static func rewards(main,run: Dictionary) -> void:
	var parent = main.screen
	UI.label(parent,"选择一项增益",Vector2(64,212),25,UI.INK)
	UI.label(parent,"本次流派　%s" % Journey.school_names(run),Vector2(316,216),19,UI.GOLD).name = "Schools164"
	UI.label(parent,"带徽记的规则增益会改变打法，数值增益受各项上限约束。",Vector2(316,247),15,UI.MUTED)
	var i = 0
	for key in Journey.offers(run):
		var data = Journey.CARDS[key]
		var rank = Journey.rank_of(key)
		var rule = Knacks.CARDS.has(key)
		var panel = card(parent,i,Journey.RANKS[rank]+("　·　"+Knacks.SCHOOLS[Knacks.CARDS[key]] if rule else ""),data[0],data[1])
		if rule:
			var badge = UI.Surface.Emblem.new()
			badge.kind = EMBLEMS[Knacks.CARDS[key]]
			badge.ink = Color("7a2418")
			badge.shade = Color(0,0,0,.16)
			badge.position = Vector2(350,9)
			badge.size = Vector2(46,46)
			panel.add_child(badge)
		if rank>0:
			# Rarity tints the sheet itself; the caption still names it.
			panel.add_theme_stylebox_override("panel",UI.Surface.make("parchment",Color("b9c8cc") if rank==1 else Color("e3bd62"),UI.OCHRE))
		choice(main,panel,"领取",key,run.turn)
		i += 1
	var reset = UI.button(parent,"刷新 · 60 远征银币" if run.reroll==0 else "本轮已刷新",Rect2(1080,208,297,48),func():main.choose_journey("reroll",run.turn))
	reset.disabled = run.silver<60 or run.reroll!=0
	if run.cards.size()>Journey.CARDS.size()-6:
		reset.disabled = true
		reset.text = "剩余增益不足以刷新"

static func trade_text(state,run: Dictionary,option: Dictionary) -> String:
	var item = Catalogue.find(state.items,option.item)
	var before = Journey.stats(state.items,run)
	var changed = run.duplicate(true)
	changed.gear[option.slot] = option.item
	var after = Journey.stats(state.items,changed)
	var summary = ""
	match option.slot:
		"lance":
			summary = "枪长 %d → %d　冲击 ×%.2f → ×%.2f" % [before.reach,after.reach,before.power,after.power]
		"shield":
			summary = "耐久 %d → %d　移盾 ×%.2f → ×%.2f" % [before.shield_capacity,after.shield_capacity,before.shield_handling,after.shield_handling]
		"armor":
			summary = "防护 %d → %d　重量 %.1f → %.1f kg" % [roundi(before.armor*100),roundi(after.armor*100),before.armor_kg,after.armor_kg]
		"helmet":
			summary = "防护 %d → %d　视野 %d%% → %d%%" % [roundi(before.helmet*100),roundi(after.helmet*100),roundi(before.helmet_vision*100),roundi(after.helmet_vision*100)]
		"horse":
			summary = "速度 %.2f → %.2f　稳定 %.2f → %.2f\n耐力 %.2f → %.2f" % [before.speed,after.speed,before.stability,after.stability,before.endurance,after.endurance]
	return item.name+"\n"+summary

static func crossroads(main,state,run: Dictionary) -> void:
	var parent = main.screen
	UI.label(parent,"选择下一站",Vector2(64,212),25,UI.INK)
	var i = 0
	for option in Journey.road(run):
		var details = str(option.text)
		var duplicate = false
		if option.has("item"):
			duplicate = option.item==run.gear[option.slot]
			details = trade_text(state,run,option)
		var heading = "第 %d 站" % run.wins
		if option.id=="elite":
			var risk = run.duplicate()
			risk.elite = true
			heading = "高风险　·　" + Journey.encounter(state.items,risk).archetype_name
		var panel = card(parent,i,heading,option.name,details)
		var caption = "前往" if option.cost==0 else "支付 %d 远征银币" % option.cost
		if option.id=="elite": caption = "接受赌约"
		if duplicate: caption = "已装备"
		elif option.cost>run.silver: caption = "还差 %d 远征银币" % (option.cost-run.silver)
		choice(main,panel,caption,option.id,run.turn).disabled = duplicate or option.cost>run.silver
		i += 1

static func summary(main,run: Dictionary) -> void:
	var panel = UI.sheet(main.screen,Rect2(276,258,888,380))
	var heading = "远征结束"
	if run.wins>=15: heading = "不败桂冠" if run.losses==0 else "桂冠得主"
	UI.label(panel,heading,Vector2(46,35),35,UI.GOLD)
	UI.label(panel,"%d 胜　%d 负　 · 　永久银币 +%d" % [run.wins,run.losses,run.payout],Vector2(46,110),25,UI.INK)
	UI.label(panel,"桂冠纹盾已收入军械库。" if run.wins>=15 else "远征行装已归还，奖励已结算。",Vector2(46,185),19,UI.MUTED)
	UI.button(panel,"选择新远征",Rect2(46,274,377,60),func():main.choose_journey("retire",run.turn),true)
	UI.button(panel,"返回营地",Rect2(462,274,377,60),main.show_home)

static func inventory(main,state,run: Dictionary) -> void:
	var panel = overlay(main)
	UI.label(panel,"远征行装",Vector2(50,32),32,UI.GOLD)
	var y = 112
	for slot in ["lance","shield","armor","helmet","horse"]:
		var item = Catalogue.find(state.items,run.gear[slot])
		UI.label(panel,Catalogue.SLOT_NAMES[slot]+"　"+item.name,Vector2(50,y),19,UI.INK,460)
		y += 57
	var stats = Journey.stats(state.items,run)
	UI.label(panel,"速度 ×%.2f　稳定 ×%.2f　耐力 ×%.2f\n冲击 ×%.2f　调枪 ×%.2f　盾耐久 %d" % [stats.speed,stats.stability,stats.endurance,stats.power,stats.lance_handling,stats.shield_capacity],Vector2(50,422),17,UI.GOLD,495)
	var scroll = ScrollContainer.new()
	scroll.position=Vector2(550,92)
	scroll.size=Vector2(560,415)
	panel.add_child(scroll)
	var rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation",14)
	scroll.add_child(rows)
	UI.label(rows,"本次流派　%s" % Journey.school_names(run),Vector2.ZERO,18,UI.GOLD,516)
	if run.cards.is_empty(): UI.label(rows,"首胜后可选择第一项增益。",Vector2.ZERO,18,UI.MUTED,516)
	for ruled in [true,false]:
		for key in run.cards:
			if Knacks.CARDS.has(key)!=ruled: continue
			var data = Journey.card(key)
			UI.label(rows,data[0]+"　"+data[1],Vector2.ZERO,17,Color("dcc184") if ruled else UI.INK,516)
	UI.button(panel,"返回",Rect2(48,533,260,53),main.show_journey)

static func overlay(main) -> Panel:
	main._clear_screen()
	main._header("骑士远征")
	return UI.panel(main.screen,Rect2(140,115,1160,630),Color(.045,.085,.065,.98))

static func confirm_end(main,turn: int) -> void:
	var panel = overlay(main)
	UI.label(panel,"放弃本次远征？",Vector2(100,105),36,UI.GOLD)
	UI.label(panel,"放弃将清空本次远征进度，不结算银币。返回营地可以保留进度。",Vector2(100,221),22,UI.INK,920)
	UI.button(panel,"继续远征",Rect2(100,390,438,59),main.show_journey,true)
	UI.button(panel,"确认放弃",Rect2(600,390,438,59),func():main.choose_journey("retire",turn))
