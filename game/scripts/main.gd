extends Node2D

const Journey = preload("res://scripts/core/expedition131.gd")
const JourneyUI = preload("res://scripts/ui/expedition_ui131.gd")
var journey_mode = "quest"
const FreeDuel120 = preload("res://scripts/core/free_duel120.gd")
const Trace099 = preload("res://scripts/core/frame_trace099.gd")
const UI = preload("res://scripts/ui/ui_factory.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
const Model = preload("res://scripts/core/joust_match.gd")
const Battle = preload("res://scripts/battle.gd")
const Art = preload("res://scripts/visual/equipment_art.gd")
const Appearance = preload("res://scripts/core/character_appearance.gd")
const WindowActivity = preload("res://scripts/core/window_activity.gd")
const PracticeGuide = preload("res://scripts/core/practice_guide.gd")
const AudioMix = preload("res://scripts/core/audio_mix.gd")
const EquipmentComparison = preload("res://scripts/ui/equipment_comparison.gd")
const HorseSkin = preload("res://scripts/visual/horse_skin.gd")
const Status098 = preload("res://scripts/ui/combat_status098.gd")
const ResultPrewarm099 = preload("res://scripts/ui/result_prewarm099.gd")
var result_details: Label
var result_detail_scroll: ScrollContainer
var result_rewards: Label
var result_progress: Label
var result_timeline: Control
var result_debug = false
var result_detail_text = ""
const Campaign = preload("res://scripts/core/campaign.gd")
const Rivals160 = preload("res://scripts/core/rivals160.gd")
const RivalUI160 = preload("res://scripts/ui/rival_ui160.gd")
const CampaignHonors122 = preload("res://scripts/core/campaign_honors122.gd")
const BACKGROUND = preload("res://assets/art/pixel_v03/tournament_field.png")

class CharacterFaceCanvas extends Node2D:
	const Face = preload("res://scripts/visual/character_face.gd")
	var appearance: Dictionary = {}
	func _draw() -> void:
		Face.draw_portrait(self,appearance,Rect2(0,0,192,240))

class LanceIcon extends Control:
	const Lance = preload("res://scripts/visual/lance_art.gd")
	var equipment: Dictionary = {}
	func _draw() -> void:
		# HORSE-065 readability: a whole lance fitted to the card width was 2-3
		# px thick, so paint, vamplate and head could not be told apart. Keep
		# the true length across the width but thicken the drawing 2.6x.
		# Every lance shares one scale (longest catalogue reach 290) so a long
		# lance visibly outreaches a light one instead of all filling the card;
		# shaft thickness never drops below 1.6x on small armoury cards.
		var length = float(equipment.get("reach",247))
		var factor = size.x/(290.0+78.0)
		var thick = Vector2(factor,minf(maxf(factor*2.6,1.6),size.y/56.0))
		draw_set_transform(Vector2(67*factor,size.y*.30),0,thick)
		Lance.draw(self,equipment,Vector2.ZERO,0,length,false,0,"arena")
		draw_set_transform(Vector2(67*factor,size.y*.74),0,thick)
		Lance.draw(self,equipment,Vector2.ZERO,0,length,false,0,"war")

class ShieldIcon extends Control:
	const ShieldArt = preload("res://scripts/visual/shield_art.gd")
	var equipment: Dictionary = {}
	func _draw() -> void:
		var factor = minf(size.x/100.0,size.y/128.0)
		ShieldArt.draw(self,equipment,size*.5,false,Color.WHITE,0.0,factor)

class FamilyIcon extends Control:
	const Heraldry=preload("res://scripts/visual/heraldry.gd")
	var design="bend"
	func _draw() -> void:
		var scale_value=minf(size.x/104,size.y/112)
		var center=size*.5
		var outline=PackedVector2Array([Vector2(-33,-43),Vector2(33,-43),Vector2(33,40),Vector2(0,27),Vector2(-33,40)])
		for i in range(outline.size()): outline[i]*=scale_value
		var outer=outline.duplicate()
		for i in range(outer.size()): outer[i]+=center
		draw_colored_polygon(outer,Heraldry.field_color(design))
		for polygon in Heraldry.clipped_charges(design,outline,scale_value):
			for i in range(polygon.size()): polygon[i]+=center
			draw_colored_polygon(polygon,Heraldry.charge_color(design))
		for polygon in Heraldry.overlay_polygons(design):
			for i in range(polygon.size()): polygon[i]*=scale_value
			for piece in Geometry2D.intersect_polygons(outline,polygon):
				for i in range(piece.size()): piece[i]+=center
				draw_colored_polygon(piece,Heraldry.field_color(design))
		outer.append(outer[0])
		draw_polyline(outer,Color("b69b64"),2)
		draw_line(center+Vector2(-39,-47)*scale_value,center+Vector2(39,-47)*scale_value,Color("b69b64"),3)

class CaparisonIcon extends Control:
	## Keep both layers alive while the canvas retains their draw commands.
	## Local-only textures can be released as soon as _draw returns.
	const HorseSkin = preload("res://scripts/visual/horse_skin.gd")
	var style = "none"
	var design = "bend"
	var coat = "bay"
	var mount_texture: Texture2D
	var cloth_texture: Texture2D

	func _ready() -> void:
		if coat=="donkey":
			mount_texture = load("res://assets/art/commons139/donkey_icon.png") as Texture2D
		else:
			mount_texture = HorseSkin.coat_texture(coat)
		cloth_texture = HorseSkin.caparison_texture(style,design)

	func _draw() -> void:
		if mount_texture==null:
			return
		var native = mount_texture.get_size()
		var fitted = native*minf(size.x/native.x,size.y/native.y)
		var area = Rect2((size-fitted)*.5,fitted)
		draw_texture_rect(mount_texture,area,false)
		if cloth_texture==null:
			return
		if coat=="donkey":
			# Extra room for the ears above the horse's common body UVs.
			var ear_height = fitted.y*51.0/393.0
			area.position.y += ear_height
			area.size.y -= ear_height
		draw_texture_rect(cloth_texture,area,false)

var ui_layer: CanvasLayer
var screen: Control
var preview: RiderView
var battle: BattleScene
var sounds: SoundBank
var page = "home"
var current_mode = "arena"
var session_id = ""
var pending_result: Dictionary = {}
var reward: Dictionary = {}
var selected_slot = "armor"
var selected_era = 0
var selected_region = 0 # 0 all, 1..4 regions, 5 shared
var selected_quality = 0 # 0 all, 1..6 qualities
var selected_item: Dictionary = {}
var info_panel: Control
var message_label: Label
var currency_label: Label
var result_visible = false
var screenshot_dir = ""
var smoke_mode = false
var shutting_down = false
var smoke_started = 0
var smoke_step = 0
var smoke_busy = false
var smoke_screens: Array = []
var smoke_original_profile: Dictionary = {}
var smoke_contacts: Array = []
var smoke_last_report = 0
var practice_match = false
const Outfit143=preload("res://scripts/core/outfit143.gd")
const Outfitter143=preload("res://scripts/ui/outfitter143.gd")
var trial_key143 := ""
var original143 := false
var trial_same143 := false
var trial_rows143 := {}
var shop_key143 := ""
var shop_confirm143 := false
## LEVEL-092: the campaign level being played (empty for free matches).
var current_level: Dictionary = {}
var level_chapter = -1
const TABS167 = 8
var level_page167 = 0
var level_selected = 0
var rival_selected160 = 0
var rival_stake161 = ""
var wager161: Dictionary = {}
var active_guide: PracticeGuide
var appearance_draft: Dictionary = {}
var character_options: Dictionary = {}
var character_face_preview: CharacterFaceCanvas
var brief_overlay: Control
var brief_return_focus: Control
var armory_scroll: ScrollContainer
var armory_scroll_offset = 0
var armory_filter_key = ""
var armory_cards: Dictionary = {}
var settings_notice: Label
var save_error_dialog: AcceptDialog
var slot_dialog: ConfirmationDialog
var audio_save_timer: Timer
var audio_save_pending = false
var audio_preview_notice: Label
var audio_preview_until = 0
var build_version = str(ProjectSettings.get_setting("application/config/version","unknown"))

func _ready() -> void:
	# Windows release must enter the OS Job before any gameplay starts.
	# This is a safety interlock, not a security boundary against manual bypass.
	if OS.get_name()=="Windows" and not OS.has_feature("editor") and OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		OS.alert("请从发布包最外层的 LanceAndLaurel.exe 启动，以启用内存保护。开发目录也可使用 Play-Latest.cmd。", "骑枪与桂冠")
		get_tree().quit(2)
		return
	UI.set_language(str(GameState.profile.settings.get("language","zh")))
	get_window().title = "骑枪与桂冠 · Lance & Laurel v"+build_version
	print("GALUMU_BUILD v",build_version)
	get_tree().auto_accept_quit = false
	add_child(WindowActivity.new())
	get_window().min_size = Vector2i(960,540)
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	AudioMix.apply(GameState.profile.settings)
	audio_save_timer = Timer.new()
	audio_save_timer.one_shot = true
	audio_save_timer.ignore_time_scale = true
	audio_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	audio_save_timer.timeout.connect(_flush_audio_settings)
	add_child(audio_save_timer)
	sounds = SoundBank.new()
	sounds.enabled = GameState.profile.settings.sound
	add_child(sounds)
	var arguments = OS.get_cmdline_user_args()
	for i in range(arguments.size()):
		if arguments[i] == "--smoke-test":
			smoke_mode = true
		if arguments[i] == "--screenshots" and i+1 < arguments.size():
			screenshot_dir = arguments[i+1]
	if smoke_mode:
		smoke_original_profile = GameState.profile.duplicate(true)
		smoke_started = Time.get_ticks_msec()
	show_home()
	if GameState.qa_input_probe:
		get_window().title = "Lance & Laurel v"+build_version+" QA - Desktop input"
		var audit = preload("res://scripts/core/desktop_input_audit.gd").new()
		audit.main = self
		add_child(audit)

func _clear_screen() -> void:
	_flush_audio_settings()
	# A loaded save may carry the other display language.
	UI.set_language(str(GameState.profile.settings.get("language","zh")))
	if screen:
		# Deferred deletion keeps the old controls alive until frame end.
		# Hide them immediately so a second queued click cannot hit stale UI.
		screen.hide()
		screen.queue_free()
	if preview:
		preview.hide()
		preview.queue_free()
		preview = null
	screen = Control.new()
	screen.theme = UI.theme()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(screen)
	message_label = null
	currency_label = null
	character_face_preview = null
	character_options.clear()
	brief_overlay = null
	brief_return_focus = null
	armory_cards.clear()

func _header(subtitle: String) -> void:
	UI.label(screen,"Lance & Laurel",Vector2(52,20),34,UI.GOLD)
	UI.label(screen,subtitle,Vector2(340,36),16,UI.MUTED)
	currency_label = UI.label(screen,"银币 %s   声望 %s" % [_short_number(int(GameState.profile.coins)),_short_number(int(GameState.profile.renown))],Vector2(1080,35),18,UI.GOLD)
	UI.ornament(screen,Vector2(52,79),1336)

func _short_number(value: int) -> String:
	if UI.Lingo.english:
		if value>=1000000: return "%.1fM" % (float(value)/1000000)
		return "%.1fK" % (float(value)/1000) if value>=10000 else str(value)
	if value>=100000000:
		return "%.1f亿" % (float(value)/100000000)
	if value>=10000:
		return "%.1f万" % (float(value)/10000)
	return str(value)

func _add_preview(point: Vector2, preview_scale: float = 1.0, stats: Dictionary = {}) -> void:
	if preview:
		preview.queue_free()
	preview = Rider.new()
	preview.fighter = Model.new("arena",GameState.player_stats() if stats.is_empty() else stats).fighters[0]
	preview.fighter.x = 0.0
	preview.fighter.aim = -0.16
	# The fitting room shows a ready stance, independent of opening inputs.
	preview.fighter.guard = .43
	preview.fighter.guard_target = .43
	preview.red = int(GameState.profile.region) == 1
	preview.position = point
	preview.scale = Vector2.ONE * preview_scale
	preview.preview = true
	add_child(preview)

func show_outfit143(key: String="ride", confirming: bool=false, notice: String="") -> void:
	if is_instance_valid(battle):_close_battle()
	current_level={}
	result_visible=false
	trial_key143=""
	trial_rows143.clear()
	var offer:=Outfit143.quote(GameState.items,GameState.profile,key,true)
	if offer.is_empty() or GameState.recovery_required:
		show_home()
		return
	page="outfit143"
	shop_key143=key
	shop_confirm143=confirming and not offer.locked and offer.price>0 and GameState.profile.coins>=offer.price
	_clear_screen()
	_header("军械库  /  试配")
	Outfitter143.render(self,GameState,offer,shop_confirm143,notice)
	queue_redraw()

func confirm_outfit143(key: String, price: int) -> void:
	if page!="outfit143" or shop_key143!=key or (price>0 and not shop_confirm143):return
	shop_confirm143=false
	var failure:=GameState.order_outfit143(key,price)
	show_outfit143(key,false,"整备完成，已保存。" if failure.is_empty() else failure)

func start_trial143(key: String) -> void:
	if page!="outfit143" or shop_confirm143 or key!=shop_key143:return
	_start_match("arena",true,null,key)

func repeat_trial143(original: bool) -> void:
	if trial_key143.is_empty() or not result_visible or page!="battle":return
	_start_match("arena",true,null,trial_key143,original)

func next_number143() -> int:
	for number in range(1,Campaign.COUNT+1):
		if number not in GameState.profile.campaign_cleared and GameState.campaign_unlocked(number):
			return number
	return 0

func next_outfit143() -> void:
	if page!="outfit143" or shop_confirm143:return
	var number:=next_number143()
	if number>0:_start_level(number)
	else:show_levels()

func show_home() -> void:
	if GameState.recovery_required:
		show_save_recovery()
		return
	page = "home"
	_apply_display_settings()
	_clear_screen()
	_header("营地")
	var era = Catalogue.era_for_renown(int(GameState.profile.renown))
	var region = int(GameState.profile.region)
	var camp = preload("res://scripts/ui/home_camp.gd").new()
	camp.equipment = GameState.player_stats()
	camp.banner_color = Catalogue.REGION_COLORS[region]
	screen.add_child(camp)
	var save_caption = "进度待保存" if GameState.profile_save_pending else "自动保存已开启"
	UI.label(screen,save_caption+"　v"+build_version,Vector2(532,33),18,UI.GOLD if GameState.profile_save_pending else UI.MUTED).name="HomeSaveStatus"
	UI.label(screen,"骑枪与桂冠",Vector2(74,104),76,UI.INK).name="HomeTitle162"
	UI.label(screen,"尘土扬起之前，决定这一枪。",Vector2(80,211),23,UI.MUTED)
	var cleared = GameState.profile.get("campaign_cleared",[]).size()
	var campaign = UI.button(screen,"关卡挑战  %d/%d" % [cleared,Campaign.COUNT],Rect2(78,270,298,96),func():show_levels(),true)
	UI.dress(campaign,"banner",Color("8c2f28"),"lance",24)
	var start = UI.button(screen,"自由对战",Rect2(394,270,298,96),show_match_setup)
	UI.dress(start,"banner",Color("2b567a"),"cross",27)
	var route143="全部关卡已通关  ·  挑战远征，争取不败桂冠。"
	var next143=next_number143()
	if next143>0:
		var prize=Campaign.reward_coins(next143,next143%Campaign.PER_CHAPTER==0)
		route143="第 %d 关首胜  +%d 银币" % [next143,prize]
		if next143==1:
			var quote=Outfit143.quote(GameState.items,GameState.profile,"padded")
			if not quote.is_empty() and quote.price>0 and int(GameState.profile.coins)+prize>=int(quote.price):
				route143+="    ·    可配齐绗缝防具"
		elif next143%Campaign.PER_CHAPTER==0:route143+="    ·    章节决战"
	UI.label(screen,route143,Vector2(80,379),22,UI.INK,612).name="CampGoal143"
	UI.dress(UI.button(screen,"军械库",Rect2(78,427,298,96),show_armory),"banner",Color("2f5f45"),"helm",27)
	UI.dress(UI.button(screen,"练习场",Rect2(394,427,298,96),show_practice_setup),"banner",Color("8a6524"),"target",27)
	UI.label(screen,"换上你的纹章与装备",Vector2(88,532),18,UI.MUTED)
	UI.label(screen,"补练实击与格挡" if _needs_combat_refresher122() else "分步上手与自由对冲",Vector2(404,532),18,UI.MUTED)
	UI.dress(UI.button(screen,"存档 / 继续进度",Rect2(78,568,298,96),show_saves),"banner",Color("4d5a63"),"scroll",23)
	var travel = "骑士远征"
	if not GameState.profile.journey.is_empty():
		travel = "远征战报" if GameState.profile.journey.stage=="ended" else "继续远征 · %d 胜" % GameState.profile.journey.wins
	var expedition=UI.button(screen,travel,Rect2(394,568,298,96),show_journey)
	expedition.name="BeginJourney"
	UI.dress(expedition,"banner",Color("5d3a6b"),"star",24)
	var board = Color("5b4128")
	UI.dress(UI.button(screen,"历史手记",Rect2(78,686,146,82),show_history),"plank",board,"book",19,30)
	UI.dress(UI.button(screen,"设置",Rect2(234,686,118,82),show_settings),"plank",board,"shoe",19,30)
	UI.dress(UI.button(screen,"玩法与制作说明",Rect2(362,686,178,82),show_help),"plank",board,"quill",17,30)
	UI.dress(UI.button(screen,"保存并退出",Rect2(550,686,142,82),_save_and_exit),"plank",board,"tent",17,30)
	var tongue = UI.button(screen,"中文" if UI.Lingo.english else "English",Rect2(966,26,96,34),toggle_language162)
	tongue.name = "Language162"
	UI.label(screen,"你的骑士",Vector2(813,122),16,UI.GOLD)
	var current_kit = GameState.profile.equipped
	var garment = Catalogue.find(GameState.items,current_kit.armor)
	var common_start = bool(garment.get("common139",false)) or garment.has("outfit158")
	var title = "乡野骑手" if common_start else Catalogue.ERA_NAMES[era]
	if garment.has("outfit158"):title=garment.quality_name
	var outfit = Catalogue.ERAS[era]+"   /   装备、坐骑与纹章随你出战"
	if common_start:
		var hat = Catalogue.find(GameState.items,current_kit.helmet)
		var mount = Catalogue.find(GameState.items,current_kit.horse)
		outfit = "%s  ·  %s  ·  %s" % [hat.get("name",""),garment.name,mount.get("name","")]
	UI.label(screen,Catalogue.REGIONS[region]+" · "+title,Vector2(813,161),25,UI.INK)
	UI.label(screen,outfit,Vector2(813,201),15,UI.INK,314)
	# With rivals the third entry shares the space of two, clear of the horse.
	var has_rivals160 = Rivals160.numbers().any(func(n):return Rivals160.unlocked(GameState.profile,n))
	var side_height160 = 62 if has_rivals160 else 94
	UI.dress(UI.button(screen,"角色外观",Rect2(1130,95,240,side_height160),show_character),"plank",board,"face",22,32)
	var try_on=UI.button(screen,"行装试配",Rect2(1130,164 if has_rivals160 else 201,240,side_height160),func():show_outfit143("ride" if GameState.profile.equipped.horse=="horse_donkey" else "padded"))
	try_on.name="OpenOutfit143"
	UI.dress(try_on,"plank",board,"coat",22,32)
	if has_rivals160:
		var waiting160 = Rivals160.waiting(GameState.profile)
		var feud160 = UI.button(screen,"宿敌名册"+("  ·  %d" % waiting160 if waiting160>0 else ""),Rect2(1130,233,240,side_height160),func():show_rivals160())
		feud160.name = "OpenRivals160"
		UI.dress(feud160,"plank",Color("6e2b22"),"swords",22,32)
	_add_preview(Vector2(1072,660),1.30)
	var champion = UI.sheet(screen,Rect2(766,690,606,94))
	var next_era = era+1
	var journey = "即将开放："+Catalogue.ERA_NAMES[next_era] if next_era<Catalogue.ERAS.size() else "历代工坊已开放"
	UI.label(champion,journey,Vector2(22,12),18,UI.GOLD)
	var record_label = UI.label(champion,"%s 胜 / %s 场" % [_short_number(int(GameState.profile.wins)),_short_number(int(GameState.profile.matches))],Vector2(452,14),15,UI.MUTED)
	record_label.size=Vector2(132,24)
	record_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var progress = ColorRect.new()
	progress.position=Vector2(22,49)
	progress.size=Vector2(562,6)
	progress.color=Color("a08a5f")
	progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	champion.add_child(progress)
	var progress_fill=ColorRect.new()
	var fraction=1.0 if next_era>=Catalogue.ERAS.size() else clampf(float(int(GameState.profile.renown)-Catalogue.ERA_REQUIREMENTS[era])/float(Catalogue.ERA_REQUIREMENTS[next_era]-Catalogue.ERA_REQUIREMENTS[era]),0,1)
	progress_fill.size=Vector2(562*fraction,6)
	progress_fill.color=Color("8c2f28")
	progress_fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_child(progress_fill)
	var honor122=CampaignHonors122.highest_title(GameState.profile)
	if GameState.profile.records131.get("perfect",false): honor122 = "不败桂冠"
	var camp_caption122="荣誉 · "+honor122 if not honor122.is_empty() else ("赢得声望，开启新的时代与工坊。" if next_era<Catalogue.ERAS.size() else "每一件收藏，都有它的来处。")
	var camp_note122=UI.label(champion,camp_caption122,Vector2(22,66),14,UI.GOLD if not honor122.is_empty() else UI.MUTED,562)
	if not honor122.is_empty():camp_note122.name="HomeChapterHonor"
	if GameState.profile_save_pending:
		UI.label(screen,"进度未保存，请到存档页重试。",Vector2(80,775),13,Color("efb566"),650)
	elif not GameState.load_notice.is_empty():
		UI.label(screen,"存档有异常，请查看存档页。",Vector2(80,775),13,Color("efb566"),650)
	_queue_opponent_assets()
	queue_redraw()

func toggle_language162() -> void:
	GameState.set_setting("language","zh" if UI.Lingo.english else "en")
	if page=="settings": show_settings()
	else: show_home()

func show_save_recovery(notice: String = "") -> void:
	page = "recovery"
	_clear_screen()
	_header("存档恢复 · 原文件保持不动")
	currency_label.text = "等待选择恢复方式"
	UI.label(screen,"先保住你的旅程",Vector2(100,152),42,UI.GOLD)
	UI.label(screen,GameState.load_notice,Vector2(104,226),23,UI.INK,1210)
	UI.label(screen,"选择恢复或开始新旅程时，游戏会先保留损坏文件副本；保留失败就不会替换原文件。",Vector2(104,312),19,UI.MUTED,1210)
	for slot in range(1,4):
		var data = GameState.read_slot(slot)
		var card = UI.sheet(screen,Rect2(104+(slot-1)*412,380,390,150))
		UI.label(card,"手动存档 %d" % slot,Vector2(18,12),23,UI.GOLD)
		UI.label(card,"没有可用的手动存档" if data.is_empty() else "%s · %s 场比赛" % [data.saved_at,_short_number(int(data.profile.matches))],Vector2(18,50),16,UI.MUTED,354)
		var button = UI.button(card,"恢复此存档",Rect2(18,91,354,42),func():_confirm_slot_operation(slot,true))
		button.disabled = data.is_empty()
	UI.button(screen,"保留损坏文件，开始新旅程",Rect2(104,590,780,65),func():
		if GameState.start_new_after_recovery():
			_apply_audio_settings()
			show_home()
		else: show_save_recovery(GameState.save_error),true)
	UI.button(screen,"退出，稍后处理",Rect2(910,590,408,65),_shutdown_and_quit)
	UI.label(screen,notice,Vector2(104,694),18,Color("efb566"),1210)
	UI.button(screen,"打开存档文件夹",Rect2(104,748,250,38),func():OS.shell_open(ProjectSettings.globalize_path(GameState.save_path).get_base_dir()))
	queue_redraw()

func show_character() -> void:
	page = "character"
	_clear_screen()
	appearance_draft = Appearance.sanitize(GameState.profile.get("appearance",Appearance.defaults()))
	_header("角色外观")
	UI.label(screen,"塑造你的骑士",Vector2(60,111),36,UI.INK)
	UI.label(screen,"即时预览；保存后用于营地与骑乘形象。",Vector2(64,170),18,UI.MUTED,850)
	UI.button(screen,"取消并返回",Rect2(1210,106,175,48),_cancel_character)
	var panel = UI.panel(screen,Rect2(60,215,590,435))
	var keys = ["face_shape","skin","brows","beard","eyes","hair"]
	var titles = ["脸型","肤色","眉毛","胡子","瞳色","发色"]
	for row in range(keys.size()):
		var field: String = keys[row]
		UI.label(panel,titles[row],Vector2(24,29+row*58),20,UI.GOLD)
		var option = OptionButton.new()
		option.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		option.position = Vector2(190,20+row*58)
		option.size = Vector2(374,46)
		for label in Appearance.OPTIONS[field]:
			option.add_item(str(label))
		option.selected = int(appearance_draft[field])
		option.item_selected.connect(func(index: int):_change_character_option(field,index))
		panel.add_child(option)
		character_options[field] = option
	UI.label(panel,"外观不改变装备属性或比赛判定。",Vector2(24,390),16,UI.MUTED,540)
	var face_panel = UI.panel(screen,Rect2(715,215,236,340),Color(.055,.10,.08,.95))
	UI.label(face_panel,"无盔头像",Vector2(24,14),18,UI.GOLD)
	character_face_preview = CharacterFaceCanvas.new()
	character_face_preview.position = Vector2(737,272)
	character_face_preview.appearance = appearance_draft.duplicate(true)
	screen.add_child(character_face_preview)
	UI.label(face_panel,"眼睛与眉须细节预览",Vector2(24,300),14,UI.MUTED,205)
	UI.label(screen,"上马预览",Vector2(1010,222),18,UI.GOLD)
	var stats = GameState.player_stats().duplicate(true)
	stats["appearance"] = appearance_draft.duplicate(true)
	_add_preview(Vector2(1170,620),.9,stats)
	UI.label(screen,"头盔按当前装备显示；闭盔会遮住部分面容。",Vector2(715,646),15,UI.MUTED,670)
	UI.button(screen,"保存并返回",Rect2(60,686,380,58),_save_character,true)
	UI.button(screen,"取消修改",Rect2(460,686,190,58),_cancel_character)
	message_label = UI.label(screen,"预览中，保存后生效。",Vector2(715,691),17,UI.MUTED,670)
	queue_redraw()

func _change_character_option(field: String, index: int) -> void:
	if page!="character" or not Appearance.OPTIONS.has(field):
		return
	appearance_draft[field] = index
	appearance_draft = Appearance.sanitize(appearance_draft)
	if is_instance_valid(preview):
		preview.fighter.stats["appearance"] = appearance_draft.duplicate(true)
		preview.queue_redraw()
	if is_instance_valid(character_face_preview):
		character_face_preview.appearance = appearance_draft.duplicate(true)
		character_face_preview.queue_redraw()
	if is_instance_valid(message_label):
		message_label.text = "预览中，保存后生效。"
		message_label.add_theme_color_override("font_color",UI.MUTED)

func _save_character() -> void:
	if page!="character":
		return
	if GameState.set_appearance(appearance_draft):
		show_home()
		return
	if is_instance_valid(message_label):
		message_label.text = "保存失败 · "+GameState.save_error+"\n修改仍在本页，可重试或取消。"
		message_label.add_theme_color_override("font_color",Color("efb566"))

func _cancel_character() -> void:
	appearance_draft.clear()
	show_home()

func _opening_line132(ai: Dictionary) -> String:
	# Read only published lesson information. Neither a live observation nor
	# the final target of a feint belongs on the briefing card.
	var lesson = str(ai.get("attack_lesson",""))
	if lesson not in ["fixed","show_line","change_once"]: return ""
	if lesson=="change_once" and 1 in ai.get("lesson_change_passes",[1,2,3]):
		return "首轮可能变线"
	var lines: Array = ai.get("lesson_lines",[])
	if lines.is_empty(): return ""
	var line = lines[posmod(int(ai.get("lesson_offset",0)),lines.size())]
	return {"head":"首轮高枪　提前护头","body":"首轮平枪　提前护胸","flank":"首轮低枪　提前护腹"}.get(line,"")

func _level_card132(card:Panel, number:int, unlocked:bool) -> void:
	# The entire card is one target. Its labels remain mouse-transparent.
	var pick=UI.button(card,"选择" if unlocked else "",Rect2(Vector2.ZERO,card.size),func():
		if level_selected==number or not GameState.campaign_unlocked(number):return
		level_selected=number
		show_levels(level_chapter))
	pick.name="SelectLevel"+str(number)
	pick.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	pick.add_theme_font_size_override("font_size",16)
	var selected=number==level_selected
	for visual in ["normal","hover","pressed","disabled","focus"]:
		var active=visual in ["hover","pressed","focus"]
		var border=UI.GOLD if selected or active else Color("6b6544")
		var fill=Color("23392e") if active and visual!="focus" else Color.TRANSPARENT
		var style=UI.Surface.make("crest",fill,border,3 if selected else (2 if active else 1))
		style.content_margin_top=117
		style.content_margin_bottom=9
		pick.add_theme_stylebox_override(visual,style)
	pick.add_theme_color_override("font_color",UI.GOLD if selected else UI.INK)
	pick.disabled=not unlocked
	if not unlocked:
		pick.focus_mode=Control.FOCUS_NONE
		pick.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pick.mouse_default_cursor_shape=Control.CURSOR_ARROW

func show_levels(chapter: int = -1, notice: String = "", tab_page: int = -1) -> void:
	# LEVEL-092: chapters of ten levels. Level n opens when n-1 is cleared.
	# LEVEL-167: twenty chapters, eight tabs at a time.
	page = "levels"
	current_level = {}
	_clear_screen()
	var levels = Campaign.levels(GameState.items)
	var frontier = GameState.campaign_frontier()
	if chapter<0:
		chapter = level_chapter if level_chapter>=0 else (frontier-1)/Campaign.PER_CHAPTER
	level_chapter = clampi(chapter,0,Campaign.CHAPTERS.size()-1)
	if level_selected<1 or (level_selected-1)/Campaign.PER_CHAPTER!=level_chapter:
		level_selected = clampi(frontier,level_chapter*Campaign.PER_CHAPTER+1,(level_chapter+1)*Campaign.PER_CHAPTER)
	var cleared: Array = GameState.profile.get("campaign_cleared",[])
	var completed122=CampaignHonors122.completed_chapters(GameState.profile)
	_header("关卡挑战　已通过 %d / %d" % [cleared.size(),Campaign.COUNT])
	UI.label(screen,("第 %d 章：%s" % [level_chapter+1,Campaign.CHAPTERS[level_chapter]])+(" · 已完成" if level_chapter in completed122 else ""),Vector2(60,90),34,UI.INK).name="ChapterHeading"
	UI.label(screen,Campaign.chapter_note(level_chapter),Vector2(64,148),17,UI.MUTED,1100).name="ChapterNote167"
	UI.button(screen,"返回营地",Rect2(1208,100,175,48),show_home)
	var last_page167 = (Campaign.CHAPTERS.size()-1)/TABS167
	level_page167 = clampi(tab_page,0,last_page167) if tab_page>=0 else level_chapter/TABS167
	for step in [-1,1]:
		var turned = level_page167+int(step)
		var arrow = UI.button(screen,"‹" if step<0 else "›",Rect2(60 if step<0 else 1337,176,43,51),func():show_levels(level_chapter,"",turned))
		arrow.name = "ChapterPagePrevious" if step<0 else "ChapterPageNext"
		arrow.disabled = turned<0 or turned>last_page167
	for c in range(level_page167*TABS167,mini(Campaign.CHAPTERS.size(),(level_page167+1)*TABS167)):
		var target = c
		var first = c*Campaign.PER_CHAPTER+1
		var tab_caption122=("✓" if c in completed122 else str(c+1))+"　"+str(Campaign.CHAPTERS[c])
		var tab = UI.button(screen,tab_caption122,Rect2(109+(c%TABS167)*153,176,147,51),func():show_levels(target),c==level_chapter)
		tab.name="ChapterTab%d" % (c+1)
		if c in completed122:tab.tooltip_text=CampaignHonors122.title(c)
		tab.add_theme_font_size_override("font_size",14)
		tab.disabled = not GameState.campaign_unlocked(first)
		if tab.disabled:
			tab.modulate = Color(1,1,1,.45)
	for i in range(Campaign.PER_CHAPTER):
		var level: Dictionary = levels[level_chapter*Campaign.PER_CHAPTER+i]
		var number = int(level.number)
		var unlocked = GameState.campaign_unlocked(number)
		var done = number in cleared
		var card = UI.panel(screen,Rect2(60+(i%5)*266,234+(i/5)*176,254,164),Color(.10,.16,.12,.96) if number==level_selected else Color(.045,.085,.065,.94))
		card.add_theme_stylebox_override("panel",UI.Surface.make("crest",Color("4a2520") if number==level_selected else (Color("1a2c24") if unlocked else Color("141c19")),UI.GOLD,0))
		_level_card132(card,number,unlocked)
		UI.label(card,("第 %d 关" % number)+("（冠军）" if bool(level.boss) else ""),Vector2(14,8),18,UI.GOLD)
		UI.label(card,"已通过" if done else ("可挑战" if unlocked else "未解锁"),Vector2(170,10),14,Color("9bd28a") if done else (UI.INK if unlocked else UI.MUTED))
		UI.label(card,str(level.opponent) if unlocked else "？？？",Vector2(14,38),17 if str(level.opponent).length()<=10 else 14,UI.INK if unlocked else UI.MUTED,176)
		UI.label(card,"%s · %s" % [level.archetype_name,"实战" if level.mode=="war" else "竞技场"],Vector2(14,66),15,UI.MUTED,166)
		var grade = ["新手装","初级装","中级装","中高级装","高级装","最高级装"][clampi(int(level.quality),0,5)]
		UI.label(card,"%s · %s" % [grade,Campaign.ai_label(level.ai)],Vector2(14,90),13,UI.MUTED,226)
		if unlocked:
			# Each rider is known by the arms on his shield.
			var arms = ShieldIcon.new()
			arms.equipment = Catalogue.stats(GameState.items,level.equipment)
			arms.position = Vector2(192,31)
			arms.size = Vector2(50,58)
			arms.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(arms)
		if Rivals160.RIVALS.has(number):
			var feud165 = UI.Surface.Emblem.new()
			feud165.name = "RivalMark%d" % number
			feud165.kind = "swords"
			feud165.ink = UI.GOLD if unlocked else UI.MUTED.darkened(.3)
			feud165.position = Vector2(150,121)
			feud165.size = Vector2(28,28)
			card.add_child(feud165)
		var purse = int(level.reward_coins) if not done else Campaign.replay_coins(number,bool(level.boss))
		UI.label(card,("重玩 %d 银币" if done else "奖励 %d 银币") % purse,Vector2(14,126),15,UI.GOLD,130)
	var selected: Dictionary = levels[level_selected-1]
	var detail = UI.sheet(screen,Rect2(60,594,1320,190))
	UI.label(detail,"第 %d 关 · %s" % [int(selected.number),str(selected.opponent)],Vector2(22,12),24,UI.GOLD,508)
	var opening=_opening_line132(selected.ai)
	var format_name="实战" if selected.mode=="war" else "竞技场"
	var briefing=UI.label(detail,format_name+("　·　"+opening if not opening.is_empty() else ""),Vector2(542,16),20,Color("efb566") if selected.mode=="war" else UI.INK,375)
	briefing.name="OpeningRead"
	briefing.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	UI.label(detail,"%s，来自%s" % [selected.archetype_name,selected.region],Vector2(22,50),17,UI.INK,860)
	if selected.has("rules167"):
		var house167 = UI.label(detail,"本关规矩："+Campaign.Rules.text(selected.rules167),Vector2(270,50),17,Color("efb566"),650)
		house167.name = "HouseRule167"
		house167.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var kit: Array = []
	for slot in ["armor","helmet","shield","lance","horse"]:
		var item = Catalogue.find(GameState.items,str(selected.equipment.get(slot,"")))
		if not item.is_empty():
			kit.append(str(item.name).split(" · ")[-1])
	UI.label(detail,"装备：" + " / ".join(kit),Vector2(22,80),15,UI.MUTED,860)
	var hint = str(selected.hint)
	if bool(GameState.profile.settings.mouse_only): hint=hint.replace("按住 W","滚轮向上")
	UI.label(detail,"对策：" + hint,Vector2(22,110),16,UI.INK,860)
	var first_clear = int(selected.number) not in cleared
	var terms = ("首次通关 +%d 银币 +%d 声望" % [int(selected.reward_coins),int(selected.reward_renown)]) if first_clear else ("重复通关 +%d 银币" % Campaign.replay_coins(int(selected.number),bool(selected.boss)))
	if first_clear and Rivals160.RIVALS.has(int(selected.number)): terms += "　·　击败后成为宿敌"
	UI.label(detail,terms,Vector2(22,145),18,UI.GOLD,860)
	var go = UI.button(detail,"出战",Rect2(960,40,330,70),func():_start_level(int(selected.number)),true)
	go.add_theme_font_size_override("font_size",26)
	go.disabled = not GameState.campaign_unlocked(int(selected.number))
	UI.button(detail,"练习前倾与防盾" if int(selected.number)>=6 and int(selected.number)<=10 else "进入练习场",Rect2(960,119,330,58),show_practice_setup)
	message_label = UI.label(screen,notice,Vector2(64,790),14,Color("efb566"),1300)
	_queue_opponent_assets(Catalogue.stats(GameState.items,selected.equipment))
	queue_redraw()

func _start_level(number: int) -> void:
	if not GameState.campaign_unlocked(number):
		show_levels(-1,"这一关尚未解锁：先通过上一关。")
		return
	current_level = Campaign.level(GameState.items,number)
	level_selected = number
	level_chapter = (number-1)/Campaign.PER_CHAPTER
	_begin_match(str(current_level.mode))

func show_rivals160(number: int = 0, notice: String = "") -> void:
	_close_battle()
	current_level = {}
	page = "rivals160"
	result_visible = false
	_clear_screen()
	_header("宿敌名册")
	if number>0 and number!=rival_selected160:
		rival_selected160 = number
		rival_stake161 = ""
	if Rivals160.unlocked(GameState.profile,rival_selected160) and Rivals160.wager(GameState.items,GameState.profile,rival_selected160,rival_stake161).is_empty(): rival_stake161 = ""
	RivalUI160.render(self,GameState,notice)
	queue_redraw()

func fight_rival160(number: int, choice: String = "") -> void:
	if not Rivals160.unlocked(GameState.profile,number): return
	var bet = Rivals160.wager(GameState.items,GameState.profile,number,choice)
	if not choice.is_empty() and bet.is_empty():
		show_rivals160(number,"赌注已不成立，请重新选择。")
		return
	rival_selected160 = number
	rival_stake161 = ""
	current_level = Rivals160.encounter(GameState.items,GameState.profile,number)
	_start_match("arena",false,null,"",false,-1,bet)

## Leaving a staked bout after the first charge concedes it. Quitting the
## whole game records nothing, so a crash never costs a stake.
func _concede_wager161() -> bool:
	if wager161.is_empty() or not is_instance_valid(battle) or not battle.stake_live161(): return false
	var number = int(current_level.number)
	var bet = wager161
	wager161 = {}
	# Once the last blow has decided the bout, its true result stands.
	var decided: bool = battle.match_model.phase=="ended"
	var winner = int(battle.match_model.result.get("winner",1)) if decided else 1
	reward = GameState.award_rival(session_id,number,0 if winner==-1 else (1 if winner==0 else -1),battle.ai_controller.passes160,bet)
	var told = _spoils_text161()
	if told.is_empty(): told = "平局，赌注原样归还"
	show_rivals160(number,("比赛已分胜负：" if decided else "中途离场算认输：")+told+"。")
	return true

func show_journey(notice: String = "") -> void:
	_close_battle()
	current_level = {}
	page = "journey"
	result_visible = false
	_clear_screen()
	_header("比武大会")
	JourneyUI.render(self,GameState,notice)
	queue_redraw()

func choose_journey(action: String, turn: int) -> void:
	if page!="journey": return
	if not GameState.journey_action(action,turn,journey_mode):
		show_journey("选择未生效，请检查余额或存档空间。")
		return
	show_journey()

func fight_journey() -> void:
	var run = GameState.profile.journey
	if page!="journey" or run.is_empty() or run.stage!="ready": return
	current_level = Journey.encounter(GameState.items,run)
	_start_match("arena")

func show_match_setup() -> void:
	page = "setup"
	current_level = {}
	_clear_screen()
	_header("选择赛制与对手")
	UI.label(screen,"自由对战",Vector2(60,105),38,UI.INK)
	UI.button(screen,"返回营地",Rect2(1208,98,175,60),show_home)
	var descriptions = ["三轮比武，落马可提前决胜。\n每轮换枪，骑手不会阵亡。","重击可能致命，护甲可减轻损伤。\n断枪沿用至本场结束，装备保留。","分步练习催马、瞄准和换盾。\n也可自由对冲，不计胜负与奖励。"]
	for i in range(3):
		var card = UI.sheet(screen,Rect2(60+i*449,183,430,260))
		var device = UI.Surface.Emblem.new()
		device.kind = ["lance","swords","target"][i]
		device.ink = Color(UI.PAPER_INK["c5a568"])
		device.shade = Color(0,0,0,.12)
		device.position = Vector2(344,16)
		device.size = Vector2(56,56)
		card.add_child(device)
		UI.label(card,["竞技场","实战","练习场"][i],Vector2(24,22),30,UI.GOLD)
		UI.label(card,descriptions[i],Vector2(24,83),19,UI.INK,382)
		var selected = i
		UI.button(card,["进入竞技场","进入实战","开始练习"][i],Rect2(24,172,382,66),func():
			if selected==2: show_practice_setup()
			else: _begin_match("war" if selected==1 else "arena"),i==0)
	UI.label(screen,"对手难度",Vector2(64,467),23,UI.GOLD)
	var kit_info=UI.label(screen,FreeDuel120.description(GameState.items,GameState.profile),Vector2(440,471),18,UI.INK,944)
	kit_info.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var tier_group=ButtonGroup.new()
	var ai_names = FreeDuel120.NAMES
	var ai_notes = FreeDuel120.NOTES
	for i in range(4):
		var difficulty = i
		# Keep focus and the original button alive when choosing a tier. One
		# generous target includes the description, even on a small screen.
		var button = UI.button(screen,ai_names[i],Rect2(60+i*337,516,318,111),func():
			if FreeDuel120.difficulty(GameState.profile)==difficulty:return
			GameState.set_setting("free_difficulty",difficulty)
			kit_info.text=FreeDuel120.description(GameState.items,GameState.profile)
			if is_instance_valid(message_label):
				message_label.text="设置尚未保存，回营地后可重试。" if not GameState.save_error.is_empty() else "")
		button.name="FreeTier"+str(i)
		button.toggle_mode = true
		button.button_group=tier_group
		button.button_pressed = FreeDuel120.difficulty(GameState.profile)==i
		UI.mark_selection(button)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size",24)
		for visual in ["normal","hover","pressed","hover_pressed"]:
			var style=button.get_theme_stylebox(visual).duplicate()
			style.content_margin_left=20
			style.content_margin_top=6
			style.content_margin_bottom=54
			button.add_theme_stylebox_override(visual,style)
		var note=UI.label(button,ai_notes[i],Vector2(20,63),17,UI.BRASS_INK if button.button_pressed else UI.INK,280)
		button.toggled.connect(func(on):note.add_theme_color_override("font_color",UI.BRASS_INK if on else UI.INK))
		for step in range(4):
			var bar=ColorRect.new()
			bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
			bar.size=Vector2(8,7+step*5)
			bar.position=Vector2(247+step*13,41-bar.size.y)
			bar.color=UI.BRASS_INK if button.button_pressed else UI.GOLD
			bar.modulate.a=1.0 if step<=i else .26
			button.add_child(bar)
			button.toggled.connect(func(on):bar.color=UI.BRASS_INK if on else UI.GOLD)
	UI.label(screen,"外观地区",Vector2(64,687),19,UI.GOLD)
	var region = OptionButton.new()
	region.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	region.position = Vector2(178,671)
	region.size = Vector2(250,60)
	for name_value in Catalogue.REGIONS:
		region.add_item(name_value)
	region.selected = int(GameState.profile.region)
	region.item_selected.connect(func(index):
		GameState.profile.region = index
		GameState.save_profile()
		if is_instance_valid(message_label):
			message_label.text = "地区设置已应用，但暂未保存；回营地可重试保存。" if not GameState.save_error.is_empty() else ""
			message_label.tooltip_text = GameState.save_error)
	screen.add_child(region)
	UI.label(screen,"仅影响装饰偏好，不改变装备属性。",Vector2(456,688),18,UI.MUTED,820)
	message_label = UI.label(screen,"设置已应用，但暂未保存；回营地可重试保存。" if not GameState.save_error.is_empty() else "",Vector2(64,772),14,Color("efb566"),1300)
	_queue_opponent_assets()
	queue_redraw()

func _needs_combat_refresher122() -> bool:
	return bool(GameState.profile.settings.get("guided_practice_v087",false)) and not bool(GameState.profile.settings.get("guided_combat_v122",false))

func _new_practice_guide122(force_full: bool = false) -> PracticeGuide:
	var lesson = PracticeGuide.new()
	if not force_full and _needs_combat_refresher122():
		lesson.step=5
		lesson.first_step=5
	return lesson

func show_practice_setup() -> void:
	page = "practice_setup"
	current_level = {}
	_clear_screen()
	_header("催马、瞄准与格挡")
	UI.label(screen,"练习场",Vector2(60,116),38,UI.INK)
	UI.button(screen,"返回营地",Rect2(1208,105,175,60),show_home)
	var guided = UI.sheet(screen,Rect2(60,220,648,326))
	UI.label(guided,"分步上马练习",Vector2(28,24),31,UI.GOLD)
	var refresher = _needs_combat_refresher122()
	var description = "旧练习记录已保留。补练实击，并在格挡后保持骑乘。\n也可从头重练八项，不影响收藏与关卡。" if refresher else "先练动作，再辨认擦过、盾挡和实击。\n教练先收枪，最后瞄胸出枪，让你练习格挡。"
	UI.label(guided,description,Vector2(28,88),21,UI.INK,592)
	var continuing = active_guide!=null and active_guide.step>0 and not active_guide.complete()
	var guide_caption = ("继续专项练习" if active_guide.first_step>0 else "继续练习 · 已完成 %d / 8" % active_guide.step) if continuing else ("补练实击与格挡" if refresher else ("重温分步练习" if GameState.profile.settings.get("guided_practice_v087",false) else "第一次上马 · 开始引导"))
	UI.button(guided,guide_caption,Rect2(28,234,592,62),func():
		var lesson = active_guide if continuing else _new_practice_guide122()
		_start_match("arena",true,lesson),true)
	if refresher:
		UI.button(guided,"从头重练八项",Rect2(28,176,250,40),func():_start_match("arena",true,_new_practice_guide122(true)))
	var free = UI.sheet(screen,Rect2(730,220,648,326))
	UI.label(free,"自由对冲练习",Vector2(28,24),31,UI.GOLD)
	UI.label(free,"完整的三轮对冲，对手会出枪并按轮次换盾。\n适合比较不同装备，练习提前瞄准和最后防守。",Vector2(28,88),21,UI.INK,592)
	UI.button(free,"进入自由练习",Rect2(28,234,592,62),func():_begin_match("arena",true))
	UI.button(screen,"盾击练习 · 稳住鞍位",Rect2(874,566,504,68),func():_start_match("arena",true,null,"",false,0))
	UI.label(screen,"练习不计胜负，不消耗银币或装备。按 Esc 可暂停。",Vector2(64,589),21,UI.MUTED,1290)
	UI.label(screen,"鼠标　按住左键催马，上下移动瞄准。提前调整枪线和盾位。",Vector2(64,650),19,UI.INK,1290)
	UI.label(screen,"触屏　左侧按住催马，上下滑动倾身，向右滑收速。右侧上下调枪，轻触底栏换盾位。",Vector2(64,700),19,UI.INK,1290)
	_queue_opponent_assets()
	queue_redraw()

func _queue_opponent_assets(level_opponent: Dictionary = {}) -> void:
	# COMM-087: a cold opponent coat/cloth cost ~18ms in its first draw.
	# Prepare only the next opponent using the existing bounded queue slices.
	# No worker threads, extra persistent texture cache, quality loss or input
	# delay. Page deletion cancels jobs that have not started; hidden pages stop.
	var opponent = level_opponent if not level_opponent.is_empty() else FreeDuel120.opponent_stats(GameState.items,GameState.profile,page=="practice_setup")
	var preparation = preload("res://scripts/ui/build_queue.gd").new()
	preparation.name = "OpponentArtPreparation"
	screen.add_child(preparation)
	# Wait for the selection to persist across a rapid sequence of taps.
	# Replacing this page discards its pending work. The match can still
	# start immediately with the normal on-demand loaders.
	if page=="levels":preparation.first_frame+=8
	var design = str(opponent.get("heraldry","bend"))
	# ART-090: the battle uses the baked battle sprites (opponent faces left).
	preparation.enqueue(func(): Art.battle_torso_for(opponent,design,-1))
	preparation.enqueue(func(): Art.battle_helmet_for(opponent))
	preparation.enqueue(func(): HorseSkin.coat_texture(str(opponent.get("horse_coat","bay"))))
	var cloth_design = preload("res://scripts/visual/heraldry.gd").mirrored_key(design,-1)
	preparation.enqueue(func(): HorseSkin.caparison_texture(str(opponent.get("caparison_style","none")),cloth_design))

func show_saves(notice: String = "") -> void:
	page = "saves"
	_clear_screen()
	_header("存档 · 收藏、装备与养成进度")
	UI.label(screen,"保留你的骑士旅程",Vector2(60,112),38,UI.INK)
	UI.button(screen,"返回营地",Rect2(1208,105,175,48),show_home)
	var auto_card = UI.panel(screen,Rect2(60,191,1320,137))
	UI.label(auto_card,"当前进度 · 尚未保存" if GameState.profile_save_pending else "当前进度 · 自动保存",Vector2(24,18),25,UI.GOLD)
	UI.label(auto_card,"银币 %s  ·  声望 %s  ·  %s 场比赛" % [_short_number(int(GameState.profile.coins)),_short_number(int(GameState.profile.renown)),_short_number(int(GameState.profile.matches))],Vector2(24,65),20,UI.INK)
	UI.button(auto_card,"立即保存",Rect2(896,43,180,50),func():show_saves("已保存当前进度" if GameState.save_profile() else GameState.save_error))
	UI.button(auto_card,"继续游戏",Rect2(1100,43,194,50),show_match_setup,true)
	for i in range(3):
		var slot = i+1
		var data = GameState.read_slot(slot)
		var card = UI.sheet(screen,Rect2(60+i*449,360,430,300))
		UI.label(card,"手动存档 %d" % slot,Vector2(24,20),26,UI.GOLD)
		if data.is_empty():
			UI.label(card,"空槽 / 暂无可读取的存档",Vector2(24,76),18,UI.MUTED,382)
		else:
			UI.label(card,data.saved_at+(" · 备份恢复" if data.recovered else ""),Vector2(24,75),16,UI.MUTED,382)
			UI.label(card,"银币 %s  ·  声望 %s\n%s · %s 场比赛" % [_short_number(int(data.profile.coins)),_short_number(int(data.profile.renown)),Catalogue.REGIONS[int(data.profile.region)],_short_number(int(data.profile.matches))],Vector2(24,112),19,UI.INK,382)
		UI.button(card,"保存到此槽" if data.is_empty() else "覆盖此槽",Rect2(24,211,184,53),func():_confirm_slot_operation(slot,false))
		var load_button = UI.button(card,"读取进度",Rect2(223,211,183,53),func():_confirm_slot_operation(slot,true))
		load_button.disabled = data.is_empty()
	UI.label(screen,"存档保留收藏、装备与设置；对冲从新比赛开始，不保存战斗中的位置。",Vector2(64,692),18,UI.MUTED,1290)
	var status_notice = notice
	if status_notice.is_empty():
		status_notice = "当前进度尚未保存，请点击「立即保存」重试。" if GameState.profile_save_pending else GameState.load_notice
	UI.label(screen,status_notice,Vector2(64,739),18,UI.GOLD,1290)
	queue_redraw()

func _confirm_slot_operation(slot: int, loading: bool) -> void:
	if is_instance_valid(slot_dialog) and not slot_dialog.is_queued_for_deletion(): return
	if not loading and GameState.read_slot(slot).is_empty():
		_perform_slot_operation(slot,false)
		return
	slot_dialog = ConfirmationDialog.new()
	slot_dialog.theme = UI.theme()
	slot_dialog.title = "读取存档 %d" % slot if loading else "覆盖存档 %d" % slot
	slot_dialog.dialog_text = ("这会用所选手动存档替换当前进度。\n原自动存档会保留为备份；尚未保存的进度会先尝试保存。" if loading else "这会将当前收藏和进度写入此槽。\n该槽上一次可用记录会保留为备份。")
	if GameState.recovery_required:
		slot_dialog.dialog_text = "这会从手动存档恢复旅程。\n游戏会先保留损坏的自动存档与备份文件。"
	slot_dialog.ok_button_text = "确认读取" if loading else "确认覆盖"
	slot_dialog.cancel_button_text = "取消"
	var dialog = slot_dialog
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.hide()
		dialog.queue_free()
		_perform_slot_operation(slot,loading))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(690,220))

func _perform_slot_operation(slot: int, loading: bool) -> void:
	var success = GameState.load_slot(slot) if loading else GameState.save_slot(slot)
	if GameState.recovery_required:
		show_save_recovery(GameState.save_error)
		return
	if loading and success:
		_apply_audio_settings()
		_apply_display_settings()
	show_saves(("已读取存档 %d；原自动存档保留为备份" if loading else "已保存到存档 %d") % slot if success else GameState.save_error)

func _save_and_exit() -> void:
	if shutting_down:
		return
	if is_instance_valid(save_error_dialog) and not save_error_dialog.is_queued_for_deletion():
		# Repeated close requests must not duplicate a modal or turn a discard
		# confirmation back into a retry dialog underneath the player's click.
		save_error_dialog.grab_focus()
		return
	if GameState.recovery_required:
		_shutdown_and_quit()
		return
	if GameState.save_profile():
		_shutdown_and_quit()
		return
	if is_instance_valid(battle) and not battle.paused and not battle.is_finished:
		battle._toggle_pause()
	var dialog = ConfirmationDialog.new()
	save_error_dialog = dialog
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	dialog.theme = UI.theme()
	dialog.title = "保存未成功"
	dialog.dialog_text = GameState.save_error+"\n游戏尚未退出，磁盘上的旧进度仍保留。\n你可以重试保存，或先返回游戏。"
	dialog.ok_button_text = "重试保存并退出"
	dialog.cancel_button_text = "返回游戏"
	var discard_button = dialog.add_button("不保存退出…",true,"discard")
	add_child(dialog)
	dialog.confirmed.connect(func():
		save_error_dialog = null
		dialog.hide()
		dialog.queue_free()
		_save_and_exit.call_deferred())
	dialog.canceled.connect(dialog.queue_free)
	dialog.custom_action.connect(func(action):
		if action!="discard":return
		save_error_dialog = null
		dialog.hide()
		dialog.queue_free()
		_confirm_discard_and_exit.call_deferred())
	dialog.popup_centered(Vector2i(720,230))
	UI.focus_actions([dialog.get_cancel_button(),dialog.get_ok_button(),discard_button])

func _confirm_discard_and_exit() -> void:
	if shutting_down or (is_instance_valid(save_error_dialog) and not save_error_dialog.is_queued_for_deletion()):return
	var dialog = ConfirmationDialog.new()
	save_error_dialog = dialog
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	dialog.theme = UI.theme()
	dialog.title = "放弃未保存的改动？"
	dialog.dialog_text = "上次成功保存之后的奖励、装备或设置改动会丢失。\n磁盘上的旧进度不会被替换。\n确定要不保存就退出吗？"
	dialog.ok_button_text = "放弃改动并退出"
	dialog.cancel_button_text = "返回游戏"
	add_child(dialog)
	dialog.confirmed.connect(_shutdown_and_quit)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(720,230))
	UI.focus_actions([dialog.get_cancel_button(),dialog.get_ok_button()])

func _shutdown_and_quit() -> void:
	if shutting_down:
		return
	shutting_down = true
	set_process(false)
	set_process_unhandled_input(false)
	get_viewport().gui_disable_input = true
	# stop() queues mixer cleanup. Keep the tree alive briefly so looped WAV
	# playbacks are released before AudioServer teardown (also after battle).
	if sounds:
		sounds.set_enabled(false)
		sounds.stop_all()
	_close_battle()
	# A timer created after a slow save/render can consume that entire frame's
	# delta immediately: the intended 120ms was only 16ms in exit QA. Audio
	# removal needs mixer work plus main-thread cleanup, so wait actual time
	# and at least two process boundaries without blocking either thread.
	var quit_after = Time.get_ticks_msec()+120
	var closing_frames = 0
	while Time.get_ticks_msec()<quit_after or closing_frames<2:
		await get_tree().process_frame
		closing_frames += 1
	get_tree().quit()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		_save_and_exit()

func _begin_match(mode: String, practice: bool = false) -> void:
	if GameState.profile.settings.get("combat_brief_v044",false):
		_start_match(mode,practice)
		return
	if is_instance_valid(brief_overlay):
		return
	brief_return_focus = get_viewport().gui_get_focus_owner()
	var shade = ColorRect.new()
	shade.color = Color(0,0,0,.70)
	shade.size = Vector2(1440,810)
	brief_overlay = shade
	screen.add_child(shade)
	var panel = UI.sheet(shade,Rect2(270,95,900,620))
	UI.label(panel,"上场前记住这四个动作",Vector2(30,24),32,UI.GOLD)
	UI.label(panel,"你在左侧。马匹自动前进，枪和盾都需要时间移动。",Vector2(30,78),20,UI.INK,840)
	var controls = [
		["催马 · 左键 / 空格","按住加速，松开恢复。全程催马容易力竭。"],
		["瞄准 · 上下移动鼠标","抬枪、压枪有过程；停手稳枪。"],
		["护头 / 护胸 / 护腹 · 1 / 2 / 3","右键或 Q 循环。频繁换位会使移盾变慢。"],
		["姿态 · W / S","前倾支撑；后仰避头，同时暴露腰腹。"]]
	if GameState.profile.settings.get("mouse_only",false):
		controls[2]=["护头 / 护胸 / 护腹 · 点击盾位","右键循环。频繁换位会使移盾变慢。"]
		controls[3]=["姿态 · 滚轮 / 中键","滚轮倾身，中键回正；后仰会暴露腰腹。"]
	for i in range(controls.size()):
		var card=UI.panel(panel,Rect2(30+(i%2)*430,124+(i/2)*96,410,82),Color(.10,.16,.12,.95))
		UI.label(card,controls[i][0],Vector2(15,10),20,UI.GOLD,380)
		UI.label(card,controls[i][1],Vector2(15,43),16,UI.INK,380)
	UI.separator(panel,Vector2(30,329),840)
	var rules = "竞技场 · 最多三轮，落马提前决胜，每轮换新枪；不会死亡。\n盾1 · 胸腹2 · 头盔3；轻触1分，擦偏0分，非擦偏断枪+1。"
	if mode=="war":
		rules = "实战 · 头部重击可致命；连续正面受创会累积，头盔不能无限抵挡。\n盾挡与擦过可存活；断枪跨轮保留，死亡不会丢失收藏。"
	elif practice:
		rules = "练习场 · 对手按轮次换盾，最多三次对冲。\n不计胜负与奖励，先熟悉加减速、瞄准和防盾。"
	UI.label(panel,rules,Vector2(30,347),19,UI.INK,840)
	UI.label(panel,"枪尖颜色与部位框提示当前枪线，并不保证最终命中。",Vector2(30,423),17,UI.GOLD,840)
	UI.label(panel,"Esc 暂停　R 重开　H 判定范围　F11 全屏",Vector2(30,465),16,UI.MUTED,840)
	var begin = UI.button(panel,"明白了，出战",Rect2(30,522,330,58),func():
		for key in ["brief_seen","combat_brief_v043","combat_brief_v044"]:
			GameState.profile.settings[key]=true
		GameState.save_profile()
		_start_match(mode,practice))
	var lesson = UI.button(panel,"先做分步练习",Rect2(380,522,260,58),func():
		_dismiss_brief()
		show_practice_setup(),true)
	var cancel = UI.button(panel,"返回选择",Rect2(660,522,210,58),_dismiss_brief)
	UI.focus_actions([lesson,begin,cancel])

func _dismiss_brief() -> void:
	if is_instance_valid(brief_overlay):
		brief_overlay.hide()
		brief_overlay.queue_free()
	brief_overlay=null
	if is_instance_valid(brief_return_focus) and brief_return_focus.is_visible_in_tree():
		brief_return_focus.grab_focus()
	brief_return_focus=null

func _start_match(mode: String, practice: bool = false, guide: PracticeGuide = null, try_kit: String = "", reference: bool = false, line153: int = -1, bet161: Dictionary = {}) -> void:
	var trace_started = Trace099.begin()
	_close_battle(false)
	# A rematch is always free of stakes. Each wager is chosen on his page.
	wager161 = bet161
	active_guide = guide if practice and mode=="arena" else null
	practice_match = practice
	current_mode = mode
	# A rematch must face the memory saved by the bout that just ended.
	if current_level.has("rival160"): current_level = Rivals160.encounter(GameState.items,GameState.profile,int(current_level.number),not wager161.is_empty())
	page = "battle"
	_clear_screen()
	if sounds:
		sounds.set_music_context("off")
	session_id = str(Time.get_ticks_usec())
	pending_result = {}
	reward = {}
	result_visible = false
	battle = Battle.new()
	battle.staged_startup = true
	battle.mode = mode
	battle.practice = practice
	battle.staked161 = not wager161.is_empty()
	if practice and guide==null and try_kit.is_empty() and mode=="arena" and line153>=0 and line153<Battle.Brace153.LINES.size():
		battle.defence_line153=line153
	if try_kit.is_empty() or try_kit!=trial_key143:trial_rows143.clear()
	original143=false
	trial_same143=false
	trial_key143=""
	if practice and guide==null and mode=="arena" and Outfit143.KITS.has(try_kit):
		var offer:=Outfit143.quote(GameState.items,GameState.profile,try_kit,true)
		if not offer.is_empty():
			trial_key143=try_kit
			trial_same143=offer.same
			original143=reference and not trial_same143
			battle.trial_stats143=(offer.before if original143 else offer.after).duplicate(true)
			battle.trial_label143="原装备" if original143 else Outfitter143.TITLES[try_kit]
			# Freeze only the trial seed. Replays test the same conditions.
			battle.demo_seed=143017
	battle.practice_guide = active_guide
	if practice:
		current_level = {}
	battle.level = current_level
	battle.autoplay = smoke_mode
	if trial_key143.is_empty():battle.demo_seed = int(current_level.get("journey_seed",271828 if smoke_mode else 0))
	battle.finished.connect(_on_match_finished)
	battle.lesson_completed.connect(_on_lesson_completed)
	battle.lesson_exit_requested.connect(_finish_lesson)
	battle.exit_requested.connect(func():
		if not trial_key143.is_empty():show_outfit143(trial_key143)
		elif _concede_wager161(): return
		else:
			_close_battle()
			show_home())
	battle.replay_requested.connect(func():
		if current_level.get("expedition",false):
			if result_visible: show_journey()
			return
		if _concede_wager161(): return
		_start_match(current_mode,practice_match,active_guide,trial_key143,original143,battle.defence_line153 if is_instance_valid(battle) else -1))
	add_child(battle)
	if not ResultPrewarm099.complete:
		# This CanvasLayer is below Battle's fully opaque preparation layer.
		# Its label owns its short lifetime even in QA with Main processing off.
		screen.add_child(ResultPrewarm099.new())
	queue_redraw()
	Trace099.end("start_match",trace_started)

func _on_lesson_completed() -> void:
	if active_guide==null or not active_guide.combat_verified(): return
	# A refresher proves the attack/block lesson, not the earlier input steps.
	# Preserve legacy completion and write all changed flags in one save.
	var changed = not bool(GameState.profile.settings.get("guided_combat_v122",false))
	GameState.profile.settings.guided_combat_v122 = true
	if active_guide.first_step==0:
		changed = changed or not bool(GameState.profile.settings.get("guided_practice_v087",false)) or not bool(GameState.profile.settings.get("combat_brief_v044",false))
		GameState.profile.settings.guided_practice_v087 = true
		GameState.profile.settings.combat_brief_v044 = true
	if changed:
		GameState.save_profile()
		GameState.profile_changed.emit()

func _finish_lesson() -> void:
	if active_guide==null or not active_guide.complete(): return
	_close_battle()
	page = "lesson_result"
	_clear_screen()
	result_visible = true
	_show_lesson_result()
	queue_redraw()

func _close_battle(resume_music: bool = true) -> void:
	var trace_started = Trace099.begin()
	if battle:
		remove_child(battle)
		battle.queue_free()
		battle = null
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if sounds and sounds.music:
		sounds.set_music_context("camp" if resume_music else "off")
	Trace099.end("close_battle",trace_started)

func _on_match_finished(result: Dictionary) -> void:
	var trace_started = Trace099.begin()
	pending_result = result
	var outcome = 0 if int(result.winner) == -1 else (1 if int(result.winner)==0 else -1)
	if practice_match:
		if active_guide!=null and is_instance_valid(battle) and battle.match_model:
			active_guide.finish_attempt(battle.match_model.fighters[0])
			if active_guide.complete(): _on_lesson_completed()
		reward = {"coins":0,"renown":0}
	elif current_level.get("expedition",false):
		reward = GameState.award_journey(session_id,outcome)
	elif current_level.has("rival160"):
		reward = GameState.award_rival(session_id,int(current_level.number),outcome,battle.ai_controller.passes160,wager161)
		wager161 = {}
	elif not current_level.is_empty():
		reward = GameState.award_level(session_id,int(current_level.number),outcome)
	else:
		reward = GameState.award_match(session_id,outcome,current_mode)
	Trace099.end("award_result",trace_started)

func _process(_delta: float) -> void:
	if battle and battle.is_finished and not result_visible:
		show_result()
	if smoke_mode:
		_run_smoke()

func _new_equipment_available122(won: bool) -> bool:
	# Derived only from this saved first-clear receipt and existing item gates.
	# No new rewards, flags, unlocks or forced purchases.
	if not won or practice_match or current_level.is_empty() or GameState.profile_save_pending:
		return false
	if reward.get("first_clear",false)!=true or int(reward.get("level",0))!=int(current_level.get("number",0)):
		return false
	var earned = int(reward.get("renown",0))
	if earned<=0: return false
	var after = int(GameState.profile.renown)
	var before = maxi(0,after-earned)
	for item in GameState.items:
		if item.get("award_only",false) or bool(item.get("legacy",false)) or str(item.id) in GameState.profile.owned: continue
		var gate = Catalogue.required_renown(item)
		if before<gate and gate<=after: return true
	return false

func _spoils_text161() -> String:
	var parts = PackedStringArray()
	for key in ["trophy","returned","lost_item"]:
		if reward.has(key): parts.append({"trophy":"夺得「%s」","returned":"拿回「%s」","lost_item":"「%s」被他拿走"}[key] % Rivals160.short_name(Catalogue.find(GameState.items,reward[key])))
	if reward.has("lost_coins"): parts.append("输掉 %d 银币" % reward.lost_coins)
	return " · ".join(parts)

func show_result() -> void:
	var trace_started = Trace099.begin()
	result_visible = true
	if active_guide:
		_show_lesson_result()
		return
	var result = pending_result
	if is_instance_valid(battle) and battle.match_model:
		for side in [0,1]:
			result["player_unseated" if side==0 else "enemy_unseated"]=bool(battle.match_model.fighters[side].get("unseated",false))
	var contacts: Array = battle.exchange_log if battle else []
	var report = preload("res://scripts/ui/combat_report.gd")
	var won = int(result.get("winner",-1)) == 0
	var draw = int(result.get("winner",-1)) == -1
	if practice_match and is_instance_valid(battle) and battle.defence_line153>=0:
		_defence_result153(battle.defence_line153,contacts,result)
		Trace099.end("show_result",trace_started)
		return
	sounds.play("win" if won else "lose",-9)
	if not trial_key143.is_empty() and is_instance_valid(battle):
		# Retain at most two small summaries for this series. No scene,
		# profile or contact history is kept after returning to the shop.
		var player=battle.match_model.fighters[0]
		trial_rows143[original143]={
			"peak":battle.trial_peak143/Model.GALLOP_SPEED,
			"approach":battle.trial_approach143/Model.GALLOP_SPEED,
			"reserve":roundi(battle.trial_reserve143),
			"hp":maxi(0,roundi(float(player.hp))),
			"passes":int(result.get("passes",battle.match_model.pass_number))
		}
		result_details=null
		Outfitter143.finish(self,contacts,result)
		Trace099.end("show_result",trace_started)
		return
	var panel = UI.panel(screen,Rect2(332,116,776,578),Color(.045,.085,.065,.98))
	# At the default 1280/1440 stretch, nearest filtering drops thin CJK
	# strokes. Filter only this text/flat-UI panel, not the pixel-art world.
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var heading = "练习结束，不计奖励" if practice_match else (("竞技场" if current_mode=="arena" else "实战")+" · "+FreeDuel120.NAMES[FreeDuel120.difficulty(GameState.profile)])
	if not current_level.is_empty():
		heading = "第 %d 关 · %s · %s · %s" % [int(current_level.number),"竞技场" if current_mode=="arena" else "实战",str(current_level.opponent),str(current_level.archetype_name)]
	if current_level.has("rival160"):
		heading = "宿敌 · %s · %s" % [current_level.opponent,current_level.archetype_name]
	if current_level.get("expedition",false):
		heading = "远征第 %d 关 · %s" % [current_level.number,current_level.opponent]
	UI.label(panel,heading,Vector2(35,22),16,UI.GOLD,520)
	var campaign_complete = not current_level.get("expedition",false) and not current_level.has("rival160") and int(current_level.get("number",0))==Campaign.COUNT and won and Campaign.all_complete(GameState.profile)
	var title = "两百关全部通过" if campaign_complete else ("平局" if draw else ("本场获胜" if won else "本场落败"))
	UI.label(panel,title,Vector2(35,62),42,UI.INK).name="ResultTitle"
	if current_mode=="arena":
		UI.label(panel,"比分 %d : %d" % [int(result.get("player_score",0)),int(result.get("enemy_score",0))],Vector2(485,76),25,UI.GOLD,255).name="ResultScore"
	var explanation = "比完后双方伤势相当。" if draw else ("比完后双方仍在马上，对手的伤势较重。" if won else "比完后双方仍在马上，你的伤势较重。")
	if result.get("reason") == "terminal":
		var player_fallen = bool(result.get("player_unseated",false))
		var enemy_fallen = bool(result.get("enemy_unseated",false))
		var loser_fallen = enemy_fallen if won else player_fallen
		if player_fallen and enemy_fallen: explanation="双方同时落马。"
		elif draw: explanation="双方均已失去战斗能力。"
		else: explanation=("对手" if won else "你")+("落马出局。" if loser_fallen else "伤重退赛。")
	elif result.get("reason") == "score":
		explanation = "比赛结束，得分较高者胜。"
	elif current_mode=="arena":
		explanation = "双方同分，伤势也相当。" if draw else ("双方同分，对手的伤势较重。" if won else "双方同分，你的伤势较重。")
	if result.get("player_dead",false) or result.get("enemy_dead",false):
		explanation = "致命一击结束对局，收藏保留。"
	if result.get("reason")=="terminal" and not contacts.is_empty():
		explanation=report.summarize(contacts,current_mode)
		if result.get("player_dead",false) or result.get("enemy_dead",false): explanation+="收藏保留。"
	UI.label(panel,explanation,Vector2(35,128),18,UI.MUTED,706)
	UI.separator(panel,Vector2(35,177),706)
	result_timeline = Status098.new()
	result_timeline.history = true
	if not practice_match and current_level.is_empty() and battle:
		result_timeline.attack_passes139=battle.ai_controller.profile.get("attack_passes",[]).duplicate()
	result_timeline.arena = current_mode=="arena"
	result_timeline.position = Vector2(35,192)
	result_timeline.size = Vector2(706,151)
	result_timeline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_timeline.name = "ContactTimeline"
	panel.add_child(result_timeline)
	result_timeline.pass_limit167 = int(result.get("pass_limit167",3))
	result_timeline.refresh([],contacts,int(result.get("passes",3)))
	result_detail_scroll = ScrollContainer.new()
	result_detail_scroll.position = Vector2(35,190)
	result_detail_scroll.size = Vector2(706,157)
	result_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(result_detail_scroll)
	var numbers = ""
	if battle:
		if current_mode=="arena": numbers="比分 %d : %d    " % [int(result.get("player_score",0)),int(result.get("enemy_score",0))]
		numbers+="生命 %s : %s\n" % [roundi(float(battle.match_model.fighters[0].hp)),roundi(float(battle.match_model.fighters[1].hp))]
	# Keep the complete report, but defer its hidden text layout until H.
	# Opening the concise result must not shape an invisible scroll of text.
	result_detail_text = numbers+report.summarize(contacts,current_mode,true)
	result_details = UI.label(result_detail_scroll,"",Vector2.ZERO,14,UI.INK,680)
	result_details.name = "ContactSummary"
	result_debug = false
	result_detail_scroll.visible = false
	UI.button(panel,"命中复盘",Rect2(608,18,133,36),func():_show_contact_review120(contacts))
	UI.label(panel,"H 查看数据",Vector2(608,550),13,UI.MUTED,125)
	var reward_text = "银币 +%d · 声望 +%d" % [int(reward.get("coins",0)),int(reward.get("renown",0))]
	if practice_match:
		reward_text = "练习不计奖励"
	elif not current_level.is_empty():
		reward_text = (("首次通关 · " if reward.get("first_clear",false) else "重玩 · ")+reward_text) if won else "本关未通过，不计奖励。"
	if current_level.has("rival160"):
		var feud160 = Rivals160.record(GameState.profile,int(current_level.number))
		reward_text = ("银币 +%d%s" % [int(reward.get("coins",0))," · 声望 +1" if int(reward.get("renown",0))>0 else ""] if won else "未取胜，不计奖励。")+"　交手 %d 胜 %d 负 %d 平" % [feud160.wins,feud160.losses,feud160.draws]
		var spoils161 = _spoils_text161()
		if not spoils161.is_empty(): reward_text = spoils161+(" · "+reward_text if won else "　交手 %d 胜 %d 负 %d 平" % [feud160.wins,feud160.losses,feud160.draws])
	if current_level.get("expedition",false):
		var run = GameState.profile.journey
		reward_text = "远征银币 +%d" % reward.silver if won else ("平局重赛 · 不扣命" if draw else "失去一条命")
		reward_text += "　剩余 %d 命" % run.lives
		if run.stage=="ended": reward_text = "远征结束 · %d 胜 · 永久银币 +%d" % [run.wins,run.payout]
	var reward_label = UI.label(panel,reward_text,Vector2(35,363),23 if won or current_level.is_empty() else 19,UI.GOLD,706)
	reward_label.name = "ResultRewards"
	result_rewards = reward_label
	reward_label.set_meta("debug_text",reward_text)
	reward_label.set_meta("normal_text",reward_text)
	var next_era = Catalogue.era_for_renown(int(GameState.profile.renown)) + 1
	var progress = "全部时期已开放；继续收集工坊与纹章。" if next_era >= Catalogue.ERAS.size() else "%s 将在声望达到 %d 时开放（目前 %d）。" % [Catalogue.ERAS[next_era],Catalogue.ERA_REQUIREMENTS[next_era],GameState.profile.renown]
	var advice = "两百关已全部通过，可重玩挑战或继续收集装备。" if campaign_complete else report.next_action(contacts,bool(GameState.profile.settings.get("mouse_only",false)),result)
	var earned_honor122=CampaignHonors122.earned_title(GameState.profile,int(current_level.get("number",0)),reward,won and not practice_match)
	if not earned_honor122.is_empty():advice="章节荣誉 · "+earned_honor122
	if current_level.has("rival160"):
		advice = Rivals160.memory_text(Rivals160.record(GameState.profile,int(current_level.number)),true)+"\n"+advice
	if advice==explanation: advice=""
	result_progress = UI.label(panel,advice,Vector2(35,408),15,UI.MUTED,706)
	result_progress.name="ResultAdvice"
	result_progress.set_meta("chapter_honor",earned_honor122)
	result_progress.set_meta("normal_text",advice)
	result_progress.set_meta("debug_text",progress)
	var bay = Catalogue.find(GameState.items,"horse_bay")
	var first_choice: bool = won and not practice_match and not GameState.profile_save_pending and not current_level.get("expedition",false) and int(current_level.get("number",0))==1 and reward.get("first_clear",false)
	var first_mount = first_choice and not bay.is_empty() and GameState.profile.equipped.horse=="horse_donkey" and bay.id not in GameState.profile.owned and int(GameState.profile.coins)>=int(bay.price)
	var suggested := Outfit143.starter_option(GameState.items,GameState.profile) if first_choice else ""
	if not suggested.is_empty():
		var slot_rect := Rect2(307,530,280,42) if first_mount else Rect2(35,530,550,42)
		UI.button(panel,"试配防具与坐骑" if first_mount else "继续试配  ·  "+Outfitter143.TITLES[suggested],slot_rect,func():show_outfit143(suggested),true).name="FirstChoice143"
	# The first victory over a listed rider opens his page in the register.
	var new_rival160: bool = won and reward.get("first_clear",false)==true and not GameState.profile_save_pending and not current_level.has("rival160") and Rivals160.RIVALS.has(int(current_level.get("number",0)))
	if new_rival160:
		var rival_number160 = int(current_level.number)
		UI.button(panel,"他想再战 · 宿敌名册",Rect2(35,530,266,42),func():show_rivals160(rival_number160)).name="NewRival160"
	if not current_level.get("expedition",false) and (first_mount or (suggested.is_empty() and _new_equipment_available122(won))):
		var notice = "查看骑乘马  ·  %d"%int(bay.price) if first_mount else "新装备已开放 · 前往军械库"
		if new_rival160: notice = "新装备 · 前往军械库"
		UI.button(panel,notice,Rect2(319 if new_rival160 else 35,530,266 if new_rival160 else (258 if first_mount else 550),42),func():
			_close_battle()
			if first_mount:
				selected_slot="horse"
				selected_item=bay
				selected_region=0
				selected_quality=0
				selected_era=-1
			show_armory()).name="MountUpgrade139" if first_mount else "NewEquipmentNotice122"
	if GameState.profile_save_pending:
		# Reuse the equipment-notice row while saving is pending; two-line
		# combat advice must remain clear above the main navigation buttons.
		var save_status = UI.label(panel,"本局进度暂未保存。",Vector2(35,538),14,Color("efb566"),360)
		save_status.name = "PendingRewardSave"
		UI.button(panel,"重试保存",Rect2(415,534,170,30),func():
			save_status.text = "本局进度已保存。" if GameState.save_profile() else "仍未保存，请检查磁盘空间或写入权限。")
	if current_level.get("expedition",false):
		var stage = GameState.profile.journey.stage
		var caption = {"pick":"选择战利品","ready":"再次挑战","road":"选择路线","ended":"查看远征战报"}[stage]
		UI.button(panel,caption,Rect2(35,470,344,56),show_journey,true).name = "NextJourney"
		UI.button(panel,"返回营地",Rect2(397,470,344,56),func():
			_close_battle()
			show_home())
		Trace099.end("show_result",trace_started)
		return
	if current_level.has("rival160"):
		var rival160 = int(current_level.number)
		var held161 = Rivals160.record(GameState.profile,rival160).held!=""
		UI.button(panel,"夺回装备  R" if held161 else "立即复赛  R",Rect2(35,470,166,56),func():_start_match("arena"),true).name = "Rematch160"
		UI.button(panel,"换装再战",Rect2(215,470,166,56),func():
			_close_battle()
			show_armory())
		UI.button(panel,"宿敌名册",Rect2(395,470,166,56),func():show_rivals160(rival160))
		UI.button(panel,"返回营地",Rect2(575,470,166,56),func():
			_close_battle()
			show_home()).name = "RivalHome160"
		Trace099.end("show_result",trace_started)
		return
	if not current_level.is_empty():
		var number = int(current_level.number)
		if won and number<Campaign.COUNT:
			UI.button(panel,"下一关",Rect2(35,470,222,56),func():
				_close_battle()
				_start_level(number+1),true)
		else:
			UI.button(panel,"重新挑战  R",Rect2(35,470,222,56),func():_start_match(current_mode,practice_match,active_guide,trial_key143,original143),true)
		if not won:
			# Keep all navigation available, with a direct recovery path to gear.
			for child in panel.get_children():
				if child is Button and child.position.y==470: child.size.x=166
			UI.button(panel,"调整装备",Rect2(215,470,166,56),func():
				_close_battle()
				show_armory())
		UI.button(panel,"关卡列表",Rect2(395 if not won else 277,470,166 if not won else 222,56),func():
			_close_battle()
			show_levels())
		UI.button(panel,"返回营地",Rect2(575 if not won else 519,470,166 if not won else 222,56),func():
			_close_battle()
			show_home())
		Trace099.end("show_result",trace_started)
		return
	UI.button(panel,"再次对冲  R",Rect2(35,470,344,56),func():_start_match(current_mode,practice_match,active_guide,trial_key143,original143),true)
	UI.button(panel,"返回营地",Rect2(397,470,344,56),func():
		_close_battle()
		show_home())
	Trace099.end("show_result",trace_started)

func _defence_result153(line:int,contacts:Array,result:Dictionary)->void:
	result_details=null
	var hit=Status098.history_hit139(contacts,1,1)
	var held=hit.get("zone","")=="shield" and not result.get("player_unseated",false) and not hit.get("ko",false)
	sounds.play("win" if held else "lose",-9)
	var panel=UI.panel(screen,Rect2(328,180,784,450),Color(.045,.085,.065,.98))
	panel.name="DefenceResult153"
	UI.label(panel,"盾击练习　/　"+Battle.Brace153.NAMES[line],Vector2(38,30),20,UI.GOLD)
	UI.label(panel,"守住鞍位" if held else ("失去鞍位" if result.get("player_unseated",false) else "未完成格挡"),Vector2(38,82),40,UI.INK)
	UI.label(panel,Battle.Brace153.outcome(hit,result),Vector2(38,158),22,UI.INK,700)
	UI.separator(panel,Vector2(38,252),708)
	UI.button(panel,"命中复盘",Rect2(38,279,218,58),func():_show_contact_review120(contacts))
	UI.button(panel,"换一条来枪",Rect2(274,279,230,58),func():_start_match("arena",true,null,"",false,(line+1)%Battle.Brace153.LINES.size()))
	UI.button(panel,"返回练习场",Rect2(522,279,224,58),func():
		_close_battle()
		show_practice_setup())
	UI.button(panel,"重试同一枪　R",Rect2(38,357,708,62),func():_start_match("arena",true,null,"",false,line),true)

func _show_contact_review120(contacts:Array)->void:
	if screen.has_node("ContactReview120"):return
	var review=preload("res://scripts/ui/contact_review120.gd").new()
	review.contacts=contacts.duplicate(true)
	review.pace155=pending_result.get("pace155",[])
	if practice_match and is_instance_valid(battle):
		review.defence_line153=battle.defence_line153
	review.mode=current_mode
	var previous_focus=get_viewport().gui_get_focus_owner()
	review.closed.connect(func():
		review.queue_free()
		if is_instance_valid(previous_focus):previous_focus.grab_focus())
	review.practice_requested.connect(func():
		if review.defence_line153>=0:
			_start_match("arena",true,null,"",false,review.defence_line153)
			return
		_close_battle()
		current_level={}
		var lesson=PracticeGuide.new()
		lesson.step=5
		lesson.first_step=5
		_start_match("arena",true,lesson))
	screen.add_child(review)

func _show_lesson_result() -> void:
	var lesson = active_guide
	var panel = UI.panel(screen,Rect2(270,110,900,590),Color(.045,.085,.065,.99))
	UI.label(panel,("专项练习已完成" if lesson.first_step>0 else "八项练习已完成") if lesson.complete() else "练习小结 · 一步一步来",Vector2(30,25),34,UI.GOLD)
	UI.label(panel,"已完成 %d / %d · 这次对冲不计胜负与奖励" % [mini(lesson.step,8)-lesson.first_step,8-lesson.first_step],Vector2(30,81),20,UI.INK,840)
	for i in range(lesson.first_step,PracticeGuide.TITLES.size()):
		var done = i<lesson.step
		var cell=i-lesson.first_step
		UI.label(panel,("完成 · " if done else "待练 · ")+PracticeGuide.TITLES[i],Vector2(30+(cell%2)*430,135+(cell/2)*52),21,UI.GOLD if done else UI.MUTED,410)
	var contact_text = "完成接触后，这里会显示实际碰到的部位。"
	var names = preload("res://scripts/visual/combat_cues.gd")
	if not lesson.last_contact.is_empty():
		contact_text = "你的一枪："+names.contact_name(lesson.last_contact)+"\n"+preload("res://scripts/core/contact_feedback.gd").explanation(lesson.last_contact)
	if not lesson.last_block.is_empty(): contact_text += "\n你的格挡："+names.contact_name(lesson.last_block)+" · "+lesson.block_feedback()
	UI.label(panel,contact_text,Vector2(30,342),17,UI.INK,840)
	var reminder = "下一步可进入竞技场：真实对手会选择空当并反击。" if lesson.complete() else "继续练习会保留已完成步骤；枪盾动作与命中仍按正常规则。"
	UI.label(panel,reminder,Vector2(30,433),15,UI.MUTED,840)
	if GameState.profile_save_pending:
		UI.label(panel,"进度尚未保存，请返回营地后到存档页重试。",Vector2(30,459),14,Color("efb566"),840)
	UI.button(panel,"进入竞技场" if lesson.complete() else "继续本次练习",Rect2(30,486,540,60),func():
		if lesson.complete(): _begin_match("arena")
		else: _start_match("arena",true,lesson),true)
	UI.button(panel,"返回营地",Rect2(590,486,280,60),func():
		_close_battle()
		show_home())

func _finish_priority(item: Dictionary) -> int:
	if item.id==selected_item.get("id"): return 3
	if item.id==GameState.profile.equipped.get(item.slot): return 2
	return 1 if item.id in GameState.profile.owned else 0

func show_armory() -> void:
	# Family arms are common decoration, not country/period/quality tiers.
	# Keep the player's gear filters so returning to armour restores them.
	var family_arms = selected_slot=="crest"
	var filter_key = "%s/%d/%d/%d" % [selected_slot,selected_era,selected_region,selected_quality]
	if page=="armory" and is_instance_valid(armory_scroll):
		armory_scroll_offset=armory_scroll.scroll_vertical
	if filter_key!=armory_filter_key:
		armory_scroll_offset=0
	armory_filter_key=filter_key
	page = "armory"
	_clear_screen()
	_header("军械库")
	UI.label(screen,"挑选武备",Vector2(55,105),37,UI.INK)
	UI.button(screen,"返回营地",Rect2(1210,100,175,48),show_home)
	# EQUIP-066: the cause of horse fatigue is shown where it is decided.
	var load_text = _load_summary(GameState.player_stats())
	UI.label(screen,load_text.text,Vector2(300,108),15,load_text.color,694)
	UI.button(screen,"行装试配",Rect2(1016,100,175,48),func():show_outfit143("padded")).name="ShopOutfit143"
	var index = 0
	for slot in Catalogue.SLOT_NAMES:
		var slot_value = str(slot)
		# Seven slots (EQUIP-066 added 马衣) share the space the six used.
		var slot_button=UI.button(screen,Catalogue.SLOT_NAMES[slot],Rect2(56+index*95,169,88,43),func():
			selected_slot = slot_value
			selected_item = {}
			show_armory(),selected_slot == slot_value)
		if slot=="crest": slot_button.add_theme_font_size_override("font_size",16)
		index += 1
	if selected_slot in ["crest","shield"]:
		UI.label(screen,"家族纹章通用，不分年代与品质；用于衣饰，盾纹固定。" if family_arms else "家族纹章用于罩袍、马衣和枪旗；盾纹随盾牌固定。",Vector2(56,215),13,UI.MUTED,810)
	var era_select = OptionButton.new()
	era_select.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	era_select.theme = UI.theme()
	era_select.position = Vector2(724,169)
	era_select.size = Vector2(210,43)
	era_select.add_item("不分年代" if family_arms else "全部年代")
	for i in range(Catalogue.ERAS.size()):
		era_select.add_item(Catalogue.ERAS[i])
	era_select.selected = 0 if family_arms else selected_era+1
	era_select.disabled = family_arms
	era_select.item_selected.connect(func(value):
		selected_era = value-1
		selected_item = {}
		show_armory())
	screen.add_child(era_select)
	var region_select = OptionButton.new()
	region_select.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	region_select.theme = UI.theme()
	region_select.position = Vector2(946,169)
	region_select.size = Vector2(199,43)
	for region_name in ["全部地区"]+Catalogue.REGIONS+["欧洲共通"]:
		region_select.add_item(region_name)
	region_select.selected = 5 if family_arms else selected_region
	region_select.disabled = family_arms
	region_select.item_selected.connect(func(value):
		selected_region = value
		selected_item = {}
		show_armory())
	screen.add_child(region_select)
	var quality_select = OptionButton.new()
	quality_select.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	quality_select.theme = UI.theme()
	quality_select.position = Vector2(1157,169)
	quality_select.size = Vector2(228,43)
	for quality_name in ["不分品质" if family_arms else "全部品质","新手","初级","中级","中高级","高级","最高级"]:
		quality_select.add_item(quality_name)
	quality_select.selected = 0 if family_arms else selected_quality
	quality_select.disabled = family_arms
	quality_select.item_selected.connect(func(value):
		selected_quality = value
		selected_item = {}
		show_armory())
	screen.add_child(quality_select)
	var scroll = ScrollContainer.new()
	scroll.name="ArmoryList"
	scroll.follow_focus = true
	armory_scroll=scroll
	scroll.position = Vector2(55,236)
	scroll.size = Vector2(830,478)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	screen.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	scroll.add_child(grid)
	var filtered: Array = []
	var families = {}
	for item in GameState.items:
		if (bool(item.get("legacy",false)) or item.has("trophy161")) and item.id not in GameState.profile.owned:
			continue
		var region_match = family_arms or selected_region==0 or item.region==("欧洲共通" if selected_region==5 else Catalogue.REGIONS[maxi(0,selected_region-1)])
		var quality_match = family_arms or selected_quality==0 or int(item.get("quality",-1))==selected_quality-1
		if item.slot == selected_slot and (family_arms or selected_era<0 or int(item.era) == selected_era) and region_match and quality_match:
			if selected_region==0 and item.has("family"):
				if families.has(item.family):
					var index_in_list = families[item.family]
					var shown = filtered[index_in_list]
					if _finish_priority(item)>_finish_priority(shown):
						filtered[index_in_list] = item
					continue
				families[item.family] = filtered.size()
			filtered.append(item)
	# Keepsakes won from rivals lead their slot.
	var keepsakes161 = filtered.filter(func(item):return item.has("trophy161"))
	if not keepsakes161.is_empty(): filtered = keepsakes161+filtered.filter(func(item):return not item.has("trophy161"))
	var build_queue = preload("res://scripts/ui/build_queue.gd").new()
	screen.add_child(build_queue)
	if not filtered.has(selected_item): selected_item = {}
	if selected_item.is_empty() and not filtered.is_empty():
		selected_item = filtered[0]
	for item in filtered:
		var item_value = item
		var card = Button.new()
		card.custom_minimum_size = Vector2(397,126)
		card.text = ""
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.clip_contents = true
		card.add_theme_font_size_override("font_size",14)
		card.tooltip_text = item.description
		card.toggle_mode = true
		# Keep selection readable while icons/details build over later frames,
		# including the rebuild immediately after buying or equipping an item.
		card.set_pressed_no_signal(item.id==selected_item.get("id",""))
		card.focus_entered.connect(func(): _fill_armory_card(card,item_value))
		card.add_theme_stylebox_override("pressed",UI.box(Color("34452f"),UI.GOLD,5))
		card.pressed.connect(func():
			selected_item = item_value
			_update_item_panel())
		grid.add_child(card)
		armory_cards[item.id]=card
		build_queue.enqueue(func(): _fill_armory_card(card,item_value),card)
	if filtered.is_empty():
		var empty=VBoxContainer.new()
		empty.custom_minimum_size=Vector2(790,160)
		empty.add_theme_constant_override("separation",18)
		grid.add_child(empty)
		UI.label(empty,"没有符合当前筛选的装备",Vector2.ZERO,24,UI.GOLD,750)
		var empty_hint = "坐骑与马衣为欧洲共通。" if selected_slot in ["horse","caparison"] else "当前地区、年代或品质下没有匹配项。"
		UI.label(empty,empty_hint+"试试清除筛选。",Vector2.ZERO,18,UI.INK,750)
		UI.button(empty,"清除筛选",Rect2(0,0,260,48),func():
			selected_region=0
			selected_era=-1
			selected_quality=0
			selected_item={}
			show_armory())
	info_panel = UI.panel(screen,Rect2(925,229,460,507),Color(.055,.10,.08,.95))
	info_panel.clip_contents = true
	UI.label(info_panel,"正在整理装备…",Vector2(22,16),22,UI.GOLD,415)
	build_queue.enqueue(func():
		if not info_panel.get_meta("details_ready",false): _update_item_panel())
	scroll.set_deferred("scroll_vertical",armory_scroll_offset)
	message_label = UI.label(screen,"",Vector2(57,744),16,UI.MUTED,830)
	queue_redraw()

func _fill_armory_card(card: Button, item: Dictionary) -> void:
	if card.get_meta("content_ready",false): return
	card.set_meta("content_ready",true)
	var owned = item.id in GameState.profile.owned
	var equipped = GameState.profile.equipped.get(item.slot) == item.id
	# Wider icon well (was 72x88): equipment differences were too small to see.
	var card_name = str(item.name)
	if item.slot in ["armor","helmet"] or item.has("family"):
		card_name = card_name.trim_prefix(str(item.region)).trim_prefix(" · ").strip_edges()
	var title = UI.label(card,("◆ " if equipped else "")+card_name,Vector2(14,10),17,UI.INK,218)
	title.tooltip_text = str(item.name)
	title.max_lines_visible = 1 if item.slot in ["armor","helmet","lance"] else 2
	if title.max_lines_visible == 1:
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var spec: String = item.get("quality_name","旧藏")
	var stats: Dictionary = item.stats
	match str(item.slot):
		"armor":
			spec = "防护 %d　重量 %.1f kg" % [roundi(float(stats.armor)*100),stats.armor_kg]
		"helmet":
			spec = "防护 %d　视野 %d%%" % [roundi(float(stats.helmet)*100),roundi(float(stats.helmet_vision)*100)]
		"lance":
			spec = "枪长 %d　调枪 ×%.2f" % [int(stats.get("reach",247)),stats.get("lance_handling",1.0)]
			var use_case = {"light":"快速改线","long":"远距先手","stout":"重击压盾"}.get(stats.get("lance_type",""),"")
			if use_case != "":
				UI.label(card,"%s · 伤害 ×%.2f" % [use_case,stats.get("power",1.0)],Vector2(14,44),14,UI.INK,218)
	if item.get("shared_form",false):
		UI.label(card,"新旧藏品共用形制",Vector2(14,44),13,UI.MUTED,218)
	var period=UI.label(card,spec,Vector2(14,65),14,UI.MUTED,218)
	period.autowrap_mode=TextServer.AUTOWRAP_OFF
	period.clip_text=true
	period.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	period.tooltip_text=period.text
	var cost = Catalogue.purchase_price(GameState.profile.owned,item)
	var price_text = "%d 银币 · 声望 %d" % [cost,Catalogue.required_renown(item)]
	if cost<int(item.price): price_text = "外观 · %d 银币" % cost
	if item.get("award_only",false): price_text = "远征十五胜解锁"
	if owned: price_text = "已装备" if equipped else "已收藏"
	if item.has("family") and owned: price_text += "  ·  四款外观"
	UI.label(card,price_text,Vector2(14,94),15,UI.GOLD,218)
	if item.slot=="horse":
		period.visible=false
		UI.label(card,"特性",Vector2(14,48),13,UI.GOLD)
		var traits=[float(item.stats.get("speed",1)),float(item.stats.get("stability",1)),float(item.stats.get("endurance",1))]
		var limits=[Vector2(.83,1.24),Vector2(.88,1.26),Vector2(.88,1.27)]
		for i in range(3):
			_small_meter(card,["速度","稳定","耐力"][i],Vector2(65,49+i*13),.12+.88*inverse_lerp(limits[i].x,limits[i].y,traits[i]),"×%.2f" % traits[i])
	elif item.slot=="shield":
		period.visible = false
		var tag = "轻盾" if str(item.stats.get("shield_class","light"))=="light" else "重盾"
		UI.label(card,tag,Vector2(14,48),13,UI.GOLD)
		var speed=float(item.stats.get("shield_speed",1))
		var leak=float(item.stats.get("shield_protection",{}).get("leak",.1))
		var capacity=float(item.stats.get("shield_capacity",150))
		_small_meter(card,"调盾",Vector2(65,49),speed/1.15,"×%.2f" % speed)
		_small_meter(card,"漏伤",Vector2(65,62),leak,"%.0f%%" % (leak*100.0))
		_small_meter(card,"耐久",Vector2(65,75),capacity/400,"%.0f" % capacity)
	_add_item_icon(card,item,Vector2(236,8),Vector2(152,100),true)

func _small_meter(parent: Control, caption: String, at: Vector2, value: float, reading: String) -> void:
	UI.label(parent,caption,at,11,UI.MUTED,34)
	UI.label(parent,reading,at+Vector2(94,0),11,UI.INK,58)
	var back=ColorRect.new()
	back.position=at+Vector2(35,4)
	back.size=Vector2(54,6)
	back.color=Color("22392e")
	back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	var fill=ColorRect.new()
	fill.size=Vector2(back.size.x*clampf(value,0,1),6)
	fill.color=Color("c2a568")
	fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)

func _player_heraldry() -> String:
	return str(GameState.player_stats().get("heraldry","bend"))

func _load_summary(stats: Dictionary) -> Dictionary:
	var Condition = Model.Condition
	var carried = Condition.load_kg(stats)
	var capacity = Condition.capacity_kg(stats)
	var ratio = carried/maxf(1.0,capacity)
	var band = "轻快" if ratio<.90 else ("适中" if ratio<1.02 else "沉重")
	var color = Color("9fd08a") if ratio<.90 else (UI.GOLD if ratio<1.02 else Color("e08a6a"))
	return {"text":"连人带装备 %d kg，坐骑承载 %d kg。当前负担%s。" % [roundi(carried),roundi(capacity),band],"color":color}

func _add_item_icon(parent: Control, item: Dictionary, point: Vector2, dimensions: Vector2, deferred_card: bool = false) -> Control:
	var icon: Control
	if item.slot=="lance":
		var lance_icon = LanceIcon.new()
		lance_icon.equipment = item.stats.duplicate()
		lance_icon.equipment["heraldry"]=_player_heraldry()
		icon = lance_icon
	elif item.slot=="shield" and item.stats.has("shield_shape"):
		# The same fixed item device is shown in the shop and on the rider.
		var shield_icon = ShieldIcon.new()
		shield_icon.equipment = item.stats.duplicate()
		icon = shield_icon
	elif item.slot=="crest":
		var crest_icon = FamilyIcon.new()
		crest_icon.design = str(item.stats.get("heraldry","bend"))
		icon = crest_icon
	elif item.slot=="caparison":
		var cloth_icon = CaparisonIcon.new()
		cloth_icon.style = str(item.stats.get("caparison_style","none"))
		cloth_icon.design = _player_heraldry()
		cloth_icon.coat = str(GameState.player_stats().get("horse_coat","bay"))
		icon = cloth_icon
	else:
		var texture: TextureRect
		if item.slot=="armor" and item.get("common139",false) and not deferred_card:
			texture = preload("res://scripts/ui/equipment_icon.gd").new()
			texture.equipment = item
			texture.immediate143 = true
			texture.texture = Art.item_icon(item)
		elif deferred_card and item.slot in ["armor","helmet"]:
			texture = preload("res://scripts/ui/equipment_icon.gd").new()
			texture.equipment = item
		else:
			texture = TextureRect.new()
			texture.texture = Art.item_icon(item)
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon = texture
	# Text controls filter smoothly, but item artwork keeps its pixel sampling.
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.position = point
	icon.size = dimensions
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	icon.set_deferred("size",dimensions)
	# Small pictures have no room beside the shafts for these captions.
	if item.slot=="lance" and dimensions.x>=120 and dimensions.y>=90:
		UI.label(icon,"比武冠头",Vector2(0,3),11,UI.MUTED)
		UI.label(icon,"实战尖头",Vector2(0,dimensions.y*.5),11,UI.MUTED)
	return icon

func _update_item_panel() -> void:
	info_panel.set_meta("details_ready",true)
	for id in armory_cards:
		armory_cards[id].set_pressed_no_signal(id==selected_item.get("id",""))
	# A selection can change twice in one frame. Leaving the outgoing
	# purchase button here until frame end made it absorb focus and
	# caused Godot to rename the replacement action.
	for child in info_panel.get_children():
		info_panel.remove_child(child)
		child.queue_free()
	if selected_item.is_empty():
		info_panel.visible=false
		return
	info_panel.visible=true
	var item = selected_item
	UI.label(info_panel,item.name,Vector2(22,16),22,UI.GOLD,415)
	UI.label(info_panel,"%s · %s" % [item.get("quality_name","旧藏"),item.get("historical_window",Catalogue.ERAS[int(item.era)])],Vector2(22,76),13,UI.MUTED,415)
	var description = item.description
	if item.has("family"):
		description = str(description).split(" 竞技场")[0]+"\n首购含所选外观，其他款仅改变外形。"
		if item.slot=="shield":
			description = "盾纹 · "+str(preload("res://scripts/visual/shield_arms098.gd").record(item.id).name)+"\n"+description
	UI.label(info_panel,description,Vector2(22,105),15,UI.INK,200)
	_add_item_icon(info_panel,item,Vector2(232,100),Vector2(206,140))
	var detail = ""
	for key in item.stats:
		var value = item.stats[key]
		match str(key):
			"armor": detail += "胸甲防护值  %d   " % roundi(float(value)*100)
			"helmet": detail += "头盔防护值  %d   " % roundi(float(value)*100)
			"helmet_vision":
				# ART-090: closed helms protect more but see less.
				detail += "视野值  %d%s   " % [roundi(float(value)*100),"（开面）" if float(value)>=.85 else ("（窄眼缝）" if float(value)<.56 else "（面甲眼缝）")]
			"power": detail += "伤害修正  ×%.2f   " % value
			"reach": detail += "枪长  %d   " % value
			"durability": detail += "耐久  %d   " % value
			"speed": detail += "速度  ×%.2f   " % value
			"stability": detail += "鞍上稳定  ×%.2f   " % value
			"endurance": detail += "耐力修正  ×%.2f   " % value
			"lance_handling": detail += "调枪速度  ×%.2f   " % value
			"shield_capacity": detail += "盾耐久  %d   " % value
			"shield_handling": detail += "换盾速度  ×%.2f   " % float(item.stats.get("shield_speed",value))
			"shield_protection": detail += "盾心漏伤系数 %d%%   额外吸震 %d%%   " % [roundi(float(value.leak)*100),roundi(float(value.absorb)*100)]
			"armor_kg","helmet_kg","shield_kg","lance_kg","caparison_kg":
				detail += "重量  %.1f kg   " % value
			"caparison_renown":
				detail += "自由对战获胜额外声望  +%d   " % value
	if item.slot=="caparison":
		detail += "不提供防护"
	elif item.slot=="crest":
		detail += "装饰纹章"
	elif item.slot=="shield":
		detail += "实际承压还受命中位置、枪线与速度影响"
	var comparison = EquipmentComparison.summarize(GameState.items,GameState.profile.equipped,item)
	var overview = ScrollContainer.new()
	overview.name = "ComparisonScroll"
	overview.position = Vector2(22,281)
	overview.size = Vector2(416,108)
	overview.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_panel.add_child(overview)
	var comparison_rows = VBoxContainer.new()
	comparison_rows.add_theme_constant_override("separation",5)
	overview.add_child(comparison_rows)
	var comparison_title = UI.label(comparison_rows,"当前已装备" if comparison.same else "对比："+comparison.current_name,Vector2.ZERO,14,UI.MUTED,394)
	comparison_title.tooltip_text = comparison_title.text
	var comparison_queue = preload("res://scripts/ui/build_queue.gd").new()
	comparison_rows.add_child(comparison_queue)
	for line in comparison.lines:
		var line_text = str(line)
		comparison_queue.enqueue(func(): UI.label(comparison_rows,line_text,Vector2.ZERO,16,UI.INK,394))
	var scroll = ScrollContainer.new()
	scroll.name = "ProvenanceScroll"
	scroll.position = Vector2(22,281)
	scroll.size = Vector2(416,108)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_panel.add_child(scroll)
	scroll.visible = false
	var compare_button = UI.button(info_panel,"换装取舍",Rect2(22,242,200,31),func():
		overview.visible=true
		scroll.visible=false)
	compare_button.name = "CompareTab"
	var details_button = UI.button(info_panel,"装备数值",Rect2(234,242,200,31),func():
		overview.visible=false
		scroll.visible=true)
	details_button.name = "DetailsTab"
	compare_button.toggle_mode=true
	details_button.toggle_mode=true
	UI.mark_selection(compare_button)
	UI.mark_selection(details_button)
	var detail_tabs = ButtonGroup.new()
	compare_button.button_group=detail_tabs
	details_button.button_group=detail_tabs
	compare_button.button_pressed=true
	var paragraphs = VBoxContainer.new()
	paragraphs.add_theme_constant_override("separation",8)
	scroll.add_child(paragraphs)
	var paragraph_queue = preload("res://scripts/ui/build_queue.gd").new()
	paragraphs.add_child(paragraph_queue)
	for text_value in [detail,"腿甲花纹只作装饰，不增加防护值。" if item.slot=="armor" else ""]:
		if str(text_value).is_empty():
			continue
		var paragraph_text = str(text_value)
		var paragraph_color = UI.GOLD if text_value==detail else UI.MUTED
		paragraph_queue.enqueue(func(): UI.label(paragraphs,paragraph_text,Vector2.ZERO,14,paragraph_color,394))
	if item.has("family"):
		for region_index in range(4):
			var variant = Catalogue.find(GameState.items,Campaign.REGION_KEYS[region_index]+"_"+item.family)
			var caption = Catalogue.REGIONS[region_index]
			if variant.id in GameState.profile.owned: caption += " ◆"
			var style = UI.button(info_panel,caption,Rect2(22+region_index*104,394,100,38),func():
				selected_item = variant
				if selected_region!=0: selected_region = region_index+1
				show_armory(),variant.id==item.id)
			style.add_theme_font_size_override("font_size",14)
			style.name = "Finish%d" % region_index
			style.tooltip_text = "预览 · "+variant.name
	else:
		UI.label(info_panel,"数值为游戏平衡设定",Vector2(242,404),12,UI.MUTED,190)
	var owned = item.id in GameState.profile.owned
	var era_unlocked = int(GameState.profile.renown)>=Catalogue.required_renown(item)
	var equipped = GameState.profile.equipped.get(item.slot) == item.id
	var price = Catalogue.purchase_price(GameState.profile.owned,item)
	var can_afford = int(GameState.profile.coins)>=price
	var action_text = ("购买外观 · %d 银币" if price<int(item.price) else "购买 · %d 银币") % price
	if equipped:
		action_text = "已装备"
	elif owned:
		action_text = "装备"
	elif item.get("award_only",false):
		action_text = "远征十五胜解锁"
	elif Rivals160.holder(GameState.profile,str(item.id))>0:
		action_text = "在宿敌手里 · 去名册赎回"
	elif not era_unlocked:
		action_text = "需要 %d 声望" % Catalogue.required_renown(item)
	elif not can_afford:
		action_text = "还差 %d 银币" % (price-int(GameState.profile.coins))
	var action = UI.button(info_panel,action_text,Rect2(22,441,412,44),func():
		if owned:
			if GameState.equip(item.id):
				show_armory()
				message_label.text="已装备 · "+str(item.name)
			else:
				message_label.text="装备未更换 · "+GameState.save_error
		else:
			var notice = GameState.purchase(item.id)
			show_armory()
			message_label.text = notice
			sounds.play("click",-12),true)
	action.name = "PurchaseOrEquip"
	action.disabled = equipped or (not owned and (item.get("award_only",false) or Rivals160.holder(GameState.profile,str(item.id))>0 or not era_unlocked or not can_afford))

func show_settings() -> void:
	page = "settings"
	_clear_screen()
	_header("设置 · 操作、画面与声音")
	var panel = UI.panel(screen,Rect2(70,123,680,656))
	UI.label(panel,"游戏设置",Vector2(28,24),34,UI.GOLD)
	var tongue = UI.button(panel,"语言 · 切换到中文" if UI.Lingo.english else "Language · English",Rect2(376,34,272,44),toggle_language162)
	tongue.name = "Language162"
	UI.check(panel,"显示血腥表现",GameState.profile.settings.blood,Vector2(28,104),func(value):_change_setting("blood",value))
	UI.label(panel,"关闭只隐藏血迹与伤口；实战依然允许死亡。",Vector2(28,150),16,UI.MUTED)
	UI.check(panel,"镜头震动",GameState.profile.settings.shake,Vector2(28,195),func(value):_change_setting("shake",value))
	UI.check(panel,"声音总开关",GameState.profile.settings.sound,Vector2(28,250),func(value):_change_setting("sound",value))
	UI.check(panel,"纯鼠标姿态控制",GameState.profile.settings.mouse_only,Vector2(28,305),func(value):_change_setting("mouse_only",value))
	UI.label(panel,"滚轮前后调倾身，中键回正；鼠标瞄准，左键加速。",Vector2(28,353),16,UI.MUTED,620)
	UI.label(panel,"自由对战难度",Vector2(28,406),19,UI.INK)
	UI.label(panel,"不改变关卡对手",Vector2(478,411),14,UI.MUTED,160)
	var difficulty = OptionButton.new()
	difficulty.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	difficulty.position = Vector2(183,398)
	difficulty.size = Vector2(280,45)
	for value in FreeDuel120.NAMES:
		difficulty.add_item(value)
	difficulty.selected = FreeDuel120.difficulty(GameState.profile)
	difficulty.item_selected.connect(func(value):_change_setting("free_difficulty",value))
	panel.add_child(difficulty)
	UI.check(panel,"垂直同步 · 撕裂时开启",bool(GameState.profile.settings.get("vsync",false)),Vector2(28,452),func(value):_change_setting("vsync",value))
	var fast159 = UI.check(panel,"高刷新率 · 120 帧",bool(GameState.profile.settings.get("high_fps",true)),Vector2(376,452),func(value):_change_setting("high_fps",value))
	fast159.custom_minimum_size.x = 0
	fast159.set_deferred("size",Vector2(272,42))
	UI.label(panel,"跟随屏幕刷新率。想省电或降低发热，可关闭并限制为 60 帧。",Vector2(28,499),15,UI.MUTED,620)
	settings_notice = UI.label(panel,"修改后自动保存",Vector2(28,538),15,UI.MUTED,620)
	UI.button(panel,"返回营地",Rect2(28,581,620,49),show_home,true)
	UI.panel(screen,Rect2(810,123,565,656),Color(.055,.10,.08,.95))
	UI.label(screen,"操作",Vector2(844,150),32,UI.GOLD)
	UI.button(screen,"音量与材质试听",Rect2(1105,150,235,45),show_sound_settings)
	var posture_controls = "滚轮上下　倾身；中键回正" if bool(GameState.profile.settings.mouse_only) else "W / S　　 前倾支撑 / 后仰避头"
	UI.label(screen,"移动鼠标　瞄准；大幅改向会失稳\n左键 / 空格　按住催马，松开减速\n1 / 2 / 3　护头 / 护胸 / 护腹（右键循环）\n"+posture_controls+"\nEsc　　　 暂停；结算后返回营地\nR 重开　　F11 全屏\nH　　　　结算详情",Vector2(844,219),22,UI.INK,510)
	UI.label(screen,"触屏　左侧按住催马，上下倾身，向右滑收速\n　　　右侧上下调枪，轻触底栏切换盾位",Vector2(844,474),17,UI.MUTED,510)
	# ART-090: closed helmets narrow the view during the charge.
	UI.check(screen,"闭面头盔遮挡视野（眼缝效果）",bool(GameState.profile.settings.get("helmet_view",true)),Vector2(844,544),func(value):_change_setting("helmet_view",value))
	UI.check(screen,"接近时放缓与命中慢动作",GameState.profile.settings.slow_motion,Vector2(844,600),func(value):_change_setting("slow_motion",value))
	UI.check(screen,"显示枪线颜色与部位提示",GameState.profile.settings.aim_cues,Vector2(844,656),func(value):_change_setting("aim_cues",value))
	var details=UI.check(screen,"详细战斗信息",bool(GameState.profile.settings.get("detailed_combat",false)),Vector2(844,708),func(value):_change_setting("detailed_combat",value))
	details.name="DetailedCombatSetting"
	UI.label(screen,"显示数值；开启后可按 H 查看命中判定。",Vector2(844,753),14,UI.MUTED,510)
	queue_redraw()

func show_sound_settings() -> void:
	page = "sound_settings"
	_clear_screen()
	_header("声音 · 音乐、蹄声与撞击，各有位置。")
	var panel = UI.panel(screen,Rect2(70,123,680,656))
	UI.label(panel,"声音设置",Vector2(28,24),34,UI.GOLD)
	UI.check(panel,"声音总开关",GameState.profile.settings.sound,Vector2(28,91),func(value):
		_change_setting("sound",value)
		if is_instance_valid(audio_preview_notice):
			audio_preview_notice.text = "声音已开启，可点击下方按钮试听。" if value else "声音已关闭；下方试听不会发声。")
	var rows = [["master_volume","总音量"],["music_volume","营地与进场音乐"],["effects_volume","撞击、马蹄与操作"],["ambience_volume","冲锋风声"]]
	for i in range(rows.size()):
		var key: String = rows[i][0]
		var y = 159.0+i*85.0
		UI.label(panel,rows[i][1],Vector2(28,y),21,UI.INK)
		var value_label = UI.label(panel,"%d%%" % roundi(AudioMix.volume(GameState.profile.settings,key)*100),Vector2(550,y),21,UI.GOLD,88)
		var slider = HSlider.new()
		slider.name = key
		slider.position = Vector2(32,y+33)
		slider.size = Vector2(593,30)
		slider.min_value = 0; slider.max_value = 100; slider.step = 5
		slider.value = AudioMix.volume(GameState.profile.settings,key)*100
		slider.tooltip_text = rows[i][1]+"：左右方向键每次调整 5%，0 为静音。"
		slider.value_changed.connect(func(value):
			value_label.text = "%d%%" % roundi(value)
			_preview_audio_volume(key,float(value)/100.0))
		panel.add_child(slider)
	settings_notice = UI.label(panel,"调整立即生效，停手后自动保存。",Vector2(28,522),17,UI.MUTED,620)
	UI.button(panel,"返回设置",Rect2(28,581,302,49),show_settings,true)
	UI.button(panel,"返回营地",Rect2(348,581,302,49),show_home)
	var samples = UI.panel(screen,Rect2(810,123,565,656),Color(.055,.10,.08,.95))
	UI.label(samples,"听清这一次接触",Vector2(28,24),30,UI.GOLD)
	UI.label(samples,"以下为相同冲速下的实击示例。\n实际交锋还会随擦碰、断枪与来势变化。",Vector2(28,86),21,UI.INK,510)
	audio_preview_notice = UI.label(samples,"点击材质试听；使用当前音量。" if AudioMix.effects_audible(GameState.profile.settings) else "音效已静音；先开启声音并调高总音量和音效。",Vector2(28,174),18,UI.MUTED,510)
	UI.button(samples,"试听 · 钢制头盔",Rect2(28,270,510,57),func():_preview_material("head","钢制头盔"))
	UI.button(samples,"试听 · 板甲胸甲",Rect2(28,343,510,57),func():_preview_material("body","板甲胸甲"))
	UI.button(samples,"试听 · 木芯盾牌",Rect2(28,416,510,57),func():_preview_material("shield","木芯盾牌"))
	UI.label(samples,"想突出蹄声与碰撞，可以降低音乐和风声。\n0% 会完全静音；设置会保留在当前存档中。",Vector2(28,520),20,UI.MUTED,510)
	queue_redraw()

func _preview_audio_volume(key: String, value: float) -> void:
	if key not in AudioMix.VOLUMES: return
	GameState.profile.settings[key] = clampf(value,0.0,1.0)
	AudioMix.apply(GameState.profile.settings)
	audio_save_pending = true
	audio_save_timer.start(.3)
	if is_instance_valid(settings_notice): settings_notice.text = "正在调整；停手后自动保存。"

func _flush_audio_settings() -> void:
	if not audio_save_pending: return
	audio_save_pending = false
	if is_instance_valid(audio_save_timer): audio_save_timer.stop()
	GameState.save_profile()
	GameState.profile_changed.emit()
	_settings_save_notice()

func _apply_audio_settings() -> void:
	AudioMix.apply(GameState.profile.settings)
	if is_instance_valid(sounds): sounds.set_enabled(GameState.profile.settings.sound)

func _preview_material(zone: String, title: String) -> void:
	if not AudioMix.effects_audible(GameState.profile.settings):
		audio_preview_notice.text = "音效已静音；先开启声音并调高总音量和音效。"
		return
	if Time.get_ticks_msec()<audio_preview_until: return
	audio_preview_until = Time.get_ticks_msec()+650
	var cue = sounds.impact_cue({"type":"hit","zone":zone,"impulse":60.0,"speed":800.0,"glanced":false},{"helmet_material":"steel","armor_material":"plate","shield_material":"wood"})
	for limited in sounds.limit_contact_group([cue]): sounds.play(limited.cue,limited.db,limited.pitch)
	audio_preview_notice.text = "试听示例："+title+" · 实击。"

func _change_setting(key: String, value: Variant) -> void:
	GameState.set_setting(key,value)
	if key=="vsync": _apply_display_settings()
	if key=="sound": _apply_audio_settings()
	_settings_save_notice()

func _settings_save_notice() -> void:
	if page in ["settings","sound_settings"] and is_instance_valid(settings_notice):
		var saved = GameState.save_error.is_empty()
		settings_notice.text = "已保存设置" if saved else "设置已应用，但暂未保存；可回营地重试保存。"
		settings_notice.add_theme_color_override("font_color",UI.MUTED if saved else Color("efb566"))
		settings_notice.tooltip_text = GameState.save_error

func _apply_display_settings() -> void:
	# Keep the independent frame cap in WindowActivity. On this Windows/GL
	# setup swap synchronization stalled isolated rendering far below budget.
	# Players can restore sync if tearing is visible; no quality or RAM change.
	if DisplayServer.get_name()=="headless": return
	var requested = DisplayServer.VSYNC_ENABLED if bool(GameState.profile.settings.get("vsync",false)) else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode()!=requested:
		DisplayServer.window_set_vsync_mode(requested)

func show_history() -> void:
	page = "history"
	_clear_screen()
	_header("历史手记 · 器物有来处，改编有说明。")
	UI.label(screen,"枪尖之外的历史",Vector2(56,107),37,UI.INK)
	UI.button(screen,"返回营地",Rect2(1210,101,175,48),show_home)
	var entries = [
		["四地区，早期共通", "12 世纪至 13 世纪早期，英、法、德、意骑手装备并不截然不同。本作先保留结构共性，再扩充地区与个人装饰。", "Met · Fashion 1000–1300", "https://www.metmuseum.org/essays/fashion-in-european-armor-1000-1300"],
		["比武也可能用尖头枪", "冠状多齿头与尖头枪头有各自赛事语境。名字中含“war”的比武并不自动等于真实战场杀敌。", "Met · Four Lance Heads", "https://www.metmuseum.org/art/collection/search/35791"],
		["钢铁并不等于僵硬", "合身战场甲与专用比武甲需要分别理解。后者可能集中保护来枪方向，前者还要兼顾多方向威胁与活动。", "Wallace · Armour A23", "https://wallacelive.wallacecollection.org/eMP/eMuseumPlus?module=collection&objectId=60514&service=ExternalInterface"],
		["马匹不只比巨大", "英格兰考古研究提醒：中世纪马匹的体格、性情、训练与用途要结合看待，不能把现代巨型挽马作为唯一模板。", "University of Exeter", "https://news-archive.exeter.ac.uk/2022/january/articles/medievalwarhorsesweresurp.html"],
		["装饰有结构和年代", "盾徽、头饰、绘画、蚀刻和镀金丰富了骑士形象。收藏可以跨时代，拼装却不应被宣传成同代原装复原。", "Met · Decoration of Armor", "https://www.metmuseum.org/essays/the-decoration-of-european-armor"],
		["我们的规则与历史边界", "竞技场非致死、先计分；实战允许致命伤。固定分道、最多三轮与平分决胜方式都是游戏改编，史实不存在统一的全欧洲计分或断枪率。", "项目考据档案 · 规则与器物分别说明", ""]]
	for i in range(entries.size()):
		var entry = entries[i]
		var card = UI.sheet(screen,Rect2(56+(i%3)*449,180+(i/3)*271,430,250))
		UI.label(card,entry[0],Vector2(20,17),23,UI.GOLD)
		UI.label(card,entry[1],Vector2(20,66),17,UI.INK,389)
		UI.label(card,entry[2],Vector2(20,190),13,UI.MUTED,389)
		if not str(entry[3]).is_empty():
			var url = str(entry[3])
			UI.button(card,"查阅来源 ↗",Rect2(255,207,150,31),func():OS.shell_open(url))
	UI.label(screen,"这里是历史启发的游戏，装备数值与奖励属于设计；史料与改编说明见本手记。",Vector2(56,750),16,UI.MUTED)
	queue_redraw()

func show_help(credits: bool = false) -> void:
	page = "help"
	_clear_screen()
	_header("玩法与制作说明 · 清楚规则，也保留器物的来处。")
	var license_path = ""
	if not OS.has_feature("editor"):
		license_path = OS.get_executable_path().get_base_dir().get_base_dir().path_join("licenses")
	preload("res://scripts/ui/help_pages.gd").build(screen,credits,func():show_help(false),func():show_help(true),show_home,license_path)
	queue_redraw()

func _draw() -> void:
	if page == "battle":
		return
	draw_texture_rect(BACKGROUND,Rect2(0,0,1440,810),false,Color(.57,.62,.55))
	for i in range(18):
		var alpha = .62 * (1.0-float(i)/18)
		draw_rect(Rect2(i*80,0,80,810),Color(.025,.055,.041,alpha))
	draw_rect(Rect2(0,0,1440,86),Color(.035,.07,.05,.92))
	draw_rect(Rect2(0,786,1440,24),Color(.03,.055,.04,.7))

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(screen) and screen.has_node("ContactReview120"):
		if event is InputEventKey and event.pressed and not event.echo and KEY_ESCAPE in [event.keycode,event.physical_keycode]:screen.get_node("ContactReview120").queue_free()
		get_viewport().set_input_as_handled()
		return
	if result_visible and is_instance_valid(result_details) and event is InputEventKey and event.pressed and not event.echo and KEY_H in [event.keycode,event.physical_keycode]:
		result_debug = not result_debug
		if result_debug and result_details.text.is_empty(): result_details.text=result_detail_text
		result_detail_scroll.visible = result_debug
		result_rewards.text = result_rewards.get_meta("debug_text" if result_debug else "normal_text")
		result_progress.text = result_progress.get_meta("debug_text" if result_debug else "normal_text")
		result_timeline.visible = not result_debug
		if not result_debug: result_timeline.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keys = [event.keycode,event.physical_keycode]
		if KEY_ESCAPE in keys and page != "battle":
			if page=="outfit143" and shop_confirm143:show_outfit143(shop_key143)
			elif is_instance_valid(brief_overlay):
				_dismiss_brief()
			else:
				show_home()
		elif KEY_R in keys and page == "battle" and result_visible:
			if current_level.get("expedition",false): return
			_start_match(current_mode,practice_match,active_guide,trial_key143,original143,battle.defence_line153 if is_instance_valid(battle) else -1)

func _run_smoke() -> void:
	if Time.get_ticks_msec()-smoke_last_report>5000:
		smoke_last_report = Time.get_ticks_msec()
		print("SMOKE_PROGRESS elapsed=",Time.get_ticks_msec()-smoke_started," step=",smoke_step," busy=",smoke_busy," phase=",battle.match_model.phase if battle else page," pass=",battle.match_model.pass_number if battle else 0," scale=",Engine.time_scale," fps=",Engine.get_frames_per_second())
	if smoke_busy:
		return
	smoke_busy = true
	var elapsed = Time.get_ticks_msec() - smoke_started
	if battle and not battle.effects.bursts.is_empty() and current_mode not in smoke_contacts:
		smoke_contacts.append(current_mode)
		await _capture("08_arena_impact" if current_mode=="arena" else "09_war_impact")
	if smoke_step == 0 and elapsed > 1000:
		await _capture("01_home")
		smoke_step = 1
	elif smoke_step == 1 and elapsed > 2100:
		show_armory()
		smoke_step = 2
	elif smoke_step == 2 and elapsed > 3100:
		await _capture("02_armory")
		show_history()
		smoke_step = 3
	elif smoke_step == 3 and elapsed > 4200:
		await _capture("03_history")
		_start_match("arena")
		smoke_step = 4
	elif smoke_step == 4 and battle and battle.match_model.phase == "charge" and battle.match_model.fighters[0].x > -330:
		await _capture("04_arena")
		smoke_step = 5
	elif smoke_step == 5 and result_visible:
		await _capture("05_result")
		smoke_step = 6
		get_tree().create_timer(1.0).timeout.connect(func():_start_match("war"))
	elif smoke_step == 6 and current_mode == "war" and battle and battle.match_model.phase == "charge" and absf(float(battle.match_model.fighters[0].x)-float(battle.match_model.fighters[1].x))<750:
		await _capture("06_war")
		smoke_step = 7
	elif smoke_step == 7 and current_mode == "war" and result_visible:
		await _capture("07_war_result")
		smoke_step = 8
		GameState.profile = smoke_original_profile
		GameState.save_profile()
		print("SMOKE_TEST_COMPLETE: " + str(smoke_screens))
		get_tree().create_timer(1.0).timeout.connect(_shutdown_and_quit)
	if elapsed > 180000:
		GameState.profile = smoke_original_profile
		GameState.save_profile()
		push_error("Smoke test timed out at step " + str(smoke_step))
		get_tree().quit(1)
	smoke_busy = false

func _capture(name_value: String) -> void:
	if screenshot_dir.is_empty():
		return
	var directory_error = DirAccess.make_dir_recursive_absolute(screenshot_dir)
	if directory_error != OK:
		push_error("Cannot create smoke capture directory: " + screenshot_dir)
		get_tree().quit(2)
		return
	await RenderingServer.frame_post_draw
	var image = get_viewport().get_texture().get_image()
	var path = screenshot_dir.path_join(name_value + ".png")
	var error = image.save_png(path)
	print("SCREENSHOT: " + path + " " + str(error))
	if error != OK:
		push_error("Smoke capture failed: " + path)
		get_tree().quit(2)
		return
	smoke_screens.append(name_value)
