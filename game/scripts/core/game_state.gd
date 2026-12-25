extends Node

signal profile_changed

const Journey = preload("res://scripts/core/expedition131.gd")
const Rivals160 = preload("res://scripts/core/rivals160.gd")
const Trace099 = preload("res://scripts/core/frame_trace099.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Appearance = preload("res://scripts/core/character_appearance.gd")
const SAVE_PATH = "user://profile_v1.json"
const BACKUP_PATH = "user://profile_v1.backup.json"
const MAX_SAVE_BYTES = 2*1024*1024
var save_path = SAVE_PATH
var backup_path = BACKUP_PATH
var items: Array = []
var profile: Dictionary = {}
var session_awarded: Dictionary = {}
var save_error = ""
var profile_save_pending = false
var profile_save_error = ""
var load_notice = ""
var recovery_required = false
var recovery_archives: Array[String] = []
var qa_input_probe = false

func _ready() -> void:
	var arguments = OS.get_cmdline_user_args()
	qa_input_probe = OS.get_executable_path().get_file().to_lower().begins_with("lanceandlaurel-qa")
	if arguments.has("--smoke-test") or arguments.has("--test-profile") or qa_input_probe:
		save_path = "user://qa_profile_v1.json"
		backup_path = "user://qa_profile_v1.backup.json"
	if qa_input_probe:
		save_path = "user://qa_desktop_profile.json"
		backup_path = "user://qa_desktop_profile.backup.json"
	items = Catalogue.load_items()
	profile = default_profile()
	load_profile()

func _exit_tree() -> void:
	preload("res://scripts/core/lingo162.gd").release()

func default_profile() -> Dictionary:
	return {"version": 1, "finishes131": true, "journey": {}, "records131": {}, "common_start139":true, "coins": 35, "renown": 0, "wins": 0, "matches": 0, "region": 0,
		# LEVEL-092: cleared campaign level numbers (1..80). Older saves load empty.
		"campaign_cleared": [],
		# RIVAL-160: results and observed habits per rival. Older saves load empty.
		"rivals160": {},
		"appearance": Appearance.defaults(),
		# EQUIP-066: "caparison_none" (bare horse) is owned by everyone, so older
		# saves without the slot load with an empty caparison slot unchanged.
		"owned": ["tunic_linen139", "hat_straw139", "lance_ash", "horse_donkey", "crest_bend", "shield_basic", "caparison_none"],
		"equipped": {"armor": "tunic_linen139", "helmet": "hat_straw139", "lance": "lance_ash", "horse": "horse_donkey", "crest": "crest_bend", "shield":"shield_basic", "caparison":"caparison_none"},
		"settings": {"blood": false, "shake": true, "sound": true, "master_volume":1.0,"music_volume":1.0,"effects_volume":1.0,"ambience_volume":1.0,"mouse_only": false, "brief_seen":false,"combat_brief_v03":false,"combat_brief_v043":false,"combat_brief_v044":false,"guided_practice_v087":false,"guided_combat_v122":false,"aim_cues":true,"slow_motion":true,"vsync":false,"high_fps":true,"helmet_view":true,"detailed_combat":false, "difficulty": 1, "free_difficulty":0, "language":"zh"}}

func load_profile() -> void:
	save_error = ""
	profile_save_pending = false
	profile_save_error = ""
	load_notice = ""
	recovery_required = false
	var had_file = false
	for path in [save_path, backup_path]:
		if not FileAccess.file_exists(path):
			continue
		had_file = true
		var data = _read_save(path)
		if not data.is_empty():
			profile = sanitize(data)
			if path == backup_path:
				load_notice = "自动存档无法读取，已恢复上一次可用备份。最近一次未写完的进度可能未包含在内。"
			return
	profile = default_profile()
	if had_file:
		recovery_required = true
		load_notice = "自动存档与备份均无法读取。原文件保持不动，请选择手动存档恢复，或保留损坏文件后开始新旅程。"

func start_new_after_recovery() -> bool:
	return _accept_recovery(default_profile()) if recovery_required else false

func _accept_recovery(recovered: Dictionary) -> bool:
	# Only called after an explicit recovery choice. Never erase the bytes that
	# might still allow manual repair, even when both automatic copies are bad.
	recovery_archives.clear()
	for path in [save_path,backup_path]:
		if not FileAccess.file_exists(path): continue
		var source = FileAccess.open(path,FileAccess.READ)
		if source == null:
			save_error = "无法读取原文件，暂未替换："+path.get_file()
			return false
		var source_length = source.get_length()
		source.close()
		if source_length > MAX_SAVE_BYTES:
			# Do not turn recovery into an unbounded disk copy/hash operation.
			save_error = "原存档异常大，暂未替换。请先备份并移走 "+path.get_file()+"，再重新启动游戏。"
			return false
		var archive = path+".damaged-"+str(Time.get_unix_time_from_system()).replace(".","-")+"-"+str(Time.get_ticks_usec())
		if FileAccess.file_exists(archive):
			save_error = "恢复副本名称冲突，请重试。"
			return false
		var error = DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(archive))
		if error != OK or FileAccess.get_sha256(path) != FileAccess.get_sha256(archive):
			return _storage_failure("无法保留损坏文件，原进度未被替换",ERR_FILE_CORRUPT if error==OK else error)
		recovery_archives.append(archive)
	recovery_required = false
	profile = sanitize(recovered)
	if not save_profile():
		recovery_required = true
		return false
	load_notice = "已保留原损坏文件并恢复可用进度。损坏副本位于存档文件夹，文件名含 damaged。"
	profile_changed.emit()
	return true

func sanitize(raw: Dictionary) -> Dictionary:
	var clean = default_profile()
	for key in ["coins", "renown", "wins", "matches"]:
		clean[key] = _safe_integer(raw.get(key), int(clean[key]),0,999999999)
	clean.journey = Journey.restore(raw.get("journey"),items)
	var records = raw.get("records131",{})
	if records is Dictionary:
		if records.has("best"): clean.records131.best = _safe_integer(records.best,0,0,999999)
		if records.get("perfect",false)==true: clean.records131.perfect = true
		if records.get("paid_day") is String: clean.records131.paid_day = records.paid_day
	clean.region = _safe_integer(raw.get("region"),0,0,3)
	if raw.get("campaign_cleared") is Array:
		for value in raw.campaign_cleared:
			if (value is int or value is float) and is_finite(float(value)):
				var number = int(value)
				if number>=1 and number<=preload("res://scripts/core/campaign.gd").COUNT and number not in clean.campaign_cleared:
					clean.campaign_cleared.append(number)
		clean.campaign_cleared.sort()
	clean.appearance = Appearance.sanitize(raw.get("appearance",{}))
	# Older saves started with three different free pieces. Preserve even
	# implicit ownership in early partial inventories; never replace a valid
	# equipped choice or charge the new mount price during load.
	if not raw.get("common_start139",false) and raw.get("equipped") is Dictionary:
		for id in ["mail_basic","helm_nasal","horse_bay"]:
			var old=Catalogue.find(items,id)
			if not old.is_empty():
				clean.owned.append(id)
				clean.equipped[old.slot]=id
	if raw.get("owned") is Array:
		for item_id in raw.owned:
			if item_id is String and not Catalogue.find(items, item_id).is_empty() and item_id not in clean.owned:
				clean.owned.append(item_id)
	if not raw.has("finishes131"):
		var credit = Catalogue.migrate_finishes(items,clean.owned)
		clean.coins = mini(999999999,clean.coins+credit)
	if raw.get("equipped") is Dictionary:
		for slot in clean.equipped:
			var item_id = str(raw.equipped.get(slot, ""))
			var item = Catalogue.find(items, item_id)
			if item_id in clean.owned and item.get("slot", "") == slot:
				clean.equipped[slot] = item_id
	clean.rivals160 = Rivals160.sanitize(raw.get("rivals160"),items,clean.owned)
	if raw.get("settings") is Dictionary:
		# The old tutorial marker includes pre-120 seven-step courses. Keep it,
		# but never infer the revised clean-hit/supported-block completion.
		for key in ["blood", "shake", "sound", "mouse_only", "brief_seen","combat_brief_v03","combat_brief_v043","combat_brief_v044","guided_practice_v087","guided_combat_v122","aim_cues","slow_motion","vsync","high_fps","helmet_view","detailed_combat"]:
			if raw.settings.get(key) is bool:
				clean.settings[key] = raw.settings[key]
		clean.settings.difficulty = _safe_integer(raw.settings.get("difficulty"),1,0,2)
		# Preserve the legacy AI field; new free-duel tiers start at the visible novice preset.
		# UI-162: display language only. Saved text and rules stay unchanged.
		if raw.settings.get("language") in ["zh","en"]: clean.settings.language = raw.settings.language
		clean.settings.free_difficulty = _safe_integer(raw.settings.get("free_difficulty"),0,0,3)
		for key in preload("res://scripts/core/audio_mix.gd").VOLUMES:
			clean.settings[key] = preload("res://scripts/core/audio_mix.gd").volume(raw.settings,key)
	return clean

func _safe_integer(value: Variant, fallback: int, low: int, high: int) -> int:
	if (value is int or value is float) and is_finite(float(value)):
		return int(clampf(float(value),low,high))
	return fallback

func save_profile() -> bool:
	var trace_started = Trace099.begin()
	var saved = _write_save(save_path,backup_path,profile)
	Trace099.end("save_total",trace_started)
	profile_save_pending = not saved
	profile_save_error = "" if saved else save_error
	return saved

func _storage_failure(message: String, error: int) -> bool:
	# Keep actionable Chinese in the player flow and diagnostic codes in logs.
	save_error = message+"。请检查磁盘空间和存档文件夹的写入权限。"
	push_warning("SAVE_IO: "+message+" ["+str(error)+": "+error_string(error)+"]")
	return false

func _write_save(path: String, backup: String, data: Dictionary) -> bool:
	if recovery_required:
		save_error = "请先选择存档恢复方式；原损坏文件尚未替换。"
		return false
	var encoded = JSON.stringify(data,"\t").to_utf8_buffer()
	if encoded.size() > MAX_SAVE_BYTES:
		save_error = "存档内容异常过大，原进度未被替换。"
		return false
	var temp_path = path + ".tmp"
	var trace_io = Trace099.begin()
	var file = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return _storage_failure("无法写入存档",FileAccess.get_open_error())
	file.store_buffer(encoded)
	file.flush()
	var write_error = file.get_error()
	file.close()
	Trace099.end("save_write_flush",trace_io)
	if write_error != OK:
		return _storage_failure("存档写入未完成",write_error)
	# The active profile may be an isolated absolute QA path. Do not open
	# user:// just to rename an unrelated file: that directory may be
	# unavailable while the selected save directory is writable.
	var absolute_path = ProjectSettings.globalize_path(path)
	var absolute_backup = ProjectSettings.globalize_path(backup)
	var absolute_temp = ProjectSettings.globalize_path(temp_path)
	if FileAccess.file_exists(path):
		# A corrupt primary must never overwrite the only usable backup.
		if not _read_save(path,data.has("format")).is_empty():
			trace_io = Trace099.begin()
			var backup_error = DirAccess.copy_absolute(absolute_path, absolute_backup)
			Trace099.end("save_backup",trace_io)
			if backup_error!=OK:
				return _storage_failure("无法备份原进度",backup_error)
	trace_io = Trace099.begin()
	var error = DirAccess.rename_absolute(absolute_temp, absolute_path)
	Trace099.end("save_replace",trace_io)
	if error != OK:
		return _storage_failure("无法保存进度",error)
	save_error = ""
	return true

func _read_save(path: String, manual: bool = false) -> Dictionary:
	# A normal full collection is far smaller than this. Bound parsing before
	# allocation so a damaged or replaced JSON cannot consume the game's Job.
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null: return {}
	var length = file.get_length()
	if length == 0 or length > MAX_SAVE_BYTES:
		file.close()
		return {}
	var content = file.get_buffer(length)
	file.close()
	var parser = JSON.new()
	if parser.parse(content.get_string_from_utf8()) != OK or not _valid_save(parser.data,manual):
		return {}
	return parser.data

func _valid_save(data: Variant, manual: bool = false) -> bool:
	if not data is Dictionary or data.get("version",0)!=1:
		return false
	if manual:
		return data.get("format","")=="lance-manual-1" and data.get("profile") is Dictionary and _valid_save(data.profile)
	return data.get("owned") is Array and data.get("equipped") is Dictionary and data.get("settings") is Dictionary

func slot_path(slot: int) -> String:
	# Derived from the active profile: QA can never touch the player's slots.
	return save_path.get_basename()+"_slot_%d.json" % slot

func read_slot(slot: int) -> Dictionary:
	if slot<1 or slot>3:
		return {}
	for path in [slot_path(slot),slot_path(slot)+".backup"]:
		if not FileAccess.file_exists(path):
			continue
		var data = _read_save(path,true)
		if data.is_empty():
			continue
		return {"profile":sanitize(data.profile),"saved_at":str(data.get("saved_at","未知时间")),"recovered":path.ends_with(".backup")}
	return {}

func save_slot(slot: int) -> bool:
	if slot<1 or slot>3:
		save_error = "存档槽不存在"
		return false
	return _write_save(slot_path(slot),slot_path(slot)+".backup",{"version":1,"format":"lance-manual-1","saved_at":Time.get_datetime_string_from_system(false,true),"profile":profile})

func load_slot(slot: int) -> bool:
	var data = read_slot(slot)
	if data.is_empty():
		save_error = "存档为空或已损坏，当前进度未改变"
		return false
	if recovery_required:
		return _accept_recovery(data.profile)
	# A manual load is intentional, but pending match rewards must first be
	# preserved in the automatic backup instead of disappearing from memory.
	if profile_save_pending and not save_profile():
		return false
	var previous = profile.duplicate(true)
	profile = data.profile
	if not save_profile():
		profile = previous
		profile_save_pending = false
		profile_save_error = ""
		return false
	profile_changed.emit()
	return true

func journey_action(action: String, turn: int, mode: String = "") -> bool:
	var run = profile.journey
	var prior = run.duplicate(true)
	var pending = profile_save_pending
	var error = profile_save_error
	if run.get("turn",-1)!=turn: return false
	if action=="retire" and not run.is_empty():
		profile.journey = {}
	elif run.is_empty():
		var day = Time.get_date_string_from_system(true)
		var seed_value = day.hash() % 2147483647 if mode=="daily" else randi_range(1,2147483646)
		profile.journey = Journey.start(mode,action,seed_value,day)
		if profile.journey.is_empty(): return false
	elif not Journey.decide(run,action):
		return false
	if not save_profile():
		profile.journey = prior
		profile_save_pending = pending
		profile_save_error = error
		return false
	profile_changed.emit()
	return true

func award_journey(session_id: String, outcome: int) -> Dictionary:
	if session_awarded.has(session_id): return {}
	var result = Journey.settle(profile,outcome)
	if result.is_empty(): return {}
	session_awarded[session_id] = true
	save_profile()
	profile_changed.emit()
	return result

func purchase(item_id: String) -> String:
	var item = Catalogue.find(items, item_id)
	if item.is_empty():
		return "物品不存在"
	if item_id in profile.owned:
		return "已经拥有"
	if Rivals160.holder(profile,item_id)>0:
		return "在宿敌手里，请到宿敌名册赎回"
	# Old starter armour is now for existing collections only. A stale
	# shortcut cannot turn a zero-price save identifier into a free upgrade.
	if item.get("legacy",false) and int(item.price)==0:
		return "旧藏装备不出售"
	if Catalogue.unlock_era(item) > Catalogue.era_for_renown(int(profile.renown)):
		return "尚未解锁这个时代"
	if int(profile.renown)<Catalogue.required_renown(item):
		return "需要 %d 声望" % Catalogue.required_renown(item)
	if item.get("award_only",false):
		return "从宿敌手里赢得" if item.has("trophy161") else "远征十五胜后解锁"
	var price = Catalogue.purchase_price(profile.owned,item)
	if int(profile.coins) < price:
		return "银币不足"
	var was_pending = profile_save_pending
	var prior_error = profile_save_error
	profile.coins -= price
	profile.owned.append(item_id)
	if not save_profile():
		profile.coins += price
		profile.owned.erase(item_id)
		profile_save_pending = was_pending
		profile_save_error = prior_error
		return "购买未完成：存档不可写，银币已退回"
	profile_changed.emit()
	return "已收入军械库"

# Fixed catalogue kits only. Requote before charging, then persist the entire
# loadout in one transaction. An old UI callback cannot charge a second time.
func order_outfit143(key: String, expected_price: int) -> String:
	if recovery_required or profile_save_pending:
		return "请先保存当前进度。"
	var offer := preload("res://scripts/core/outfit143.gd").quote(items,profile,key)
	if offer.is_empty() or int(offer.price)!=expected_price:return "装束已变更，请重新确认。"
	if offer.same:return "当前已装备。"
	if int(profile.coins)<int(offer.price):return "银币不足。"
	var old_kit: Dictionary = profile.equipped
	var old_owned: Array = profile.owned
	var old_coins: int = profile.coins
	var prior_error: String = profile_save_error
	profile.owned=old_owned.duplicate()
	profile.owned.append_array(offer.missing)
	profile.coins-=offer.price
	profile.equipped=offer.equipment
	if not save_profile():
		profile.owned=old_owned
		profile.equipped=old_kit
		profile.coins=old_coins
		profile_save_pending=false
		profile_save_error=prior_error
		return "未能保存。银币与装备已恢复。"
	profile_changed.emit()
	return ""

func equip(item_id: String) -> bool:
	var item = Catalogue.find(items, item_id)
	if item.is_empty() or item_id not in profile.owned:
		return false
	var previous = profile.equipped[item.slot]
	var was_pending = profile_save_pending
	var prior_error = profile_save_error
	profile.equipped[item.slot] = item_id
	if not save_profile():
		profile.equipped[item.slot] = previous
		profile_save_pending = was_pending
		profile_save_error = prior_error
		return false
	profile_changed.emit()
	return true

func award_match(session_id: String, outcome: int, mode: String) -> Dictionary:
	if session_awarded.has(session_id):
		return {}
	session_awarded[session_id] = true
	var coins = 55 if outcome < 0 else (110 if outcome == 0 else 180)
	var renown = 1 if outcome <= 0 else 3
	if mode == "war":
		coins += 30
	# EQUIP-067: a caparison is display, not protection; winning under your
	# arms adds a little renown (user approved a non-combat benefit).
	if outcome > 0:
		renown += int(Catalogue.find(items,str(profile.equipped.get("caparison",""))).get("stats",{}).get("caparison_renown",0))
	profile.coins += coins
	profile.renown += renown
	profile.matches += 1
	if outcome > 0:
		profile.wins += 1
	save_profile()
	profile_changed.emit()
	return {"coins": coins, "renown": renown}

## LEVEL-092: highest level the player may enter (the next uncleared one).
func campaign_frontier() -> int:
	var Campaign = preload("res://scripts/core/campaign.gd")
	var frontier = 1
	while frontier in profile.get("campaign_cleared",[]) and frontier<Campaign.COUNT:
		frontier += 1
	return frontier

func campaign_unlocked(number: int) -> bool:
	return number>=1 and number<=preload("res://scripts/core/campaign.gd").COUNT and (number<=campaign_frontier() or number in profile.get("campaign_cleared",[]))

## Coins only for passing a level: the full purse and renown the first time,
## a quarter of the purse on repeat clears. Losses and draws pay nothing.
func award_level(session_id: String, number: int, outcome: int) -> Dictionary:
	if session_awarded.has(session_id):
		return {}
	session_awarded[session_id] = true
	var Campaign = preload("res://scripts/core/campaign.gd")
	var level = Campaign.level(items,number)
	var result = {"coins":0,"renown":0,"first_clear":false,"level":number}
	profile.matches += 1
	if outcome>0 and not level.is_empty():
		var first = number not in profile.campaign_cleared
		result.first_clear = first
		result.coins = int(level.reward_coins) if first else Campaign.replay_coins(number,bool(level.boss))
		result.renown = int(level.reward_renown) if first else 0
		if first:
			profile.campaign_cleared.append(number)
			profile.campaign_cleared.sort()
		profile.coins += int(result.coins)
		profile.renown += int(result.renown)
		profile.wins += 1
	save_profile()
	profile_changed.emit()
	return result

## A rival pays only on a win. The bout, its purse and his memory of the
## player are written in one save, once per session.
func award_rival(session_id: String, number: int, outcome: int, passes: Dictionary, bet: Dictionary = {}) -> Dictionary:
	if session_awarded.has(session_id) or not Rivals160.unlocked(profile,number): return {}
	session_awarded[session_id] = true
	var before = Rivals160.record(profile,number)
	var result = {"coins":0,"renown":0}
	if outcome>0:
		result = {"coins":Rivals160.coins(number,before),"renown":Rivals160.renown(before)}
		profile.coins += result.coins
		profile.renown += result.renown
		profile.wins += 1
	profile.matches += 1
	var entry = Rivals160.remember(profile,number,outcome,passes)
	_settle_stake161(entry,number,outcome,bet,result)
	save_profile()
	profile_changed.emit()
	return result

## WAGER-161. A win brings home any piece he holds and, if staked, his
## keepsake. A loss gives up the stake. A draw leaves everything in place.
func _settle_stake161(entry: Dictionary, number: int, outcome: int, bet: Dictionary, result: Dictionary) -> void:
	if outcome>0:
		if entry.held!="":
			if entry.held not in profile.owned: profile.owned.append(entry.held)
			result.returned = entry.held
			entry.held = ""
		if not bet.is_empty() and not Rivals160.has_trophy(profile,number):
			result.trophy = str(Rivals160.trophy(items,number).id)
			profile.owned.append(result.trophy)
	elif outcome<0 and not bet.is_empty():
		if bet.kind=="coins":
			result.lost_coins = mini(int(profile.coins),int(bet.amount))
			profile.coins -= result.lost_coins
		elif bet.item in profile.owned:
			Rivals160.surrender(items,profile,bet.item)
			entry.held = bet.item
			result.lost_item = bet.item

func ransom161(number: int) -> String:
	var entry: Dictionary = Rivals160.record(profile,number)
	var item = Catalogue.find(items,str(entry.held))
	if item.is_empty(): return "他手里没有你的东西"
	var price = Rivals160.ransom(profile.owned,item)
	if int(profile.coins)<price: return "还差 %d 银币" % (price-int(profile.coins))
	var before = profile.duplicate(true)
	var was_pending = profile_save_pending
	var prior_error = profile_save_error
	profile.coins -= price
	if item.id not in profile.owned: profile.owned.append(item.id)
	entry.held = ""
	if not save_profile():
		profile = before
		profile_save_pending = was_pending
		profile_save_error = prior_error
		return "赎回未完成：存档不可写，银币已退回"
	profile_changed.emit()
	return "已赎回「%s」，到军械库换上" % Rivals160.short_name(item)

func player_stats() -> Dictionary:
	var stats = Catalogue.stats(items, profile.equipped)
	stats.appearance = Appearance.sanitize(profile.get("appearance",{}))
	return stats

func set_appearance(data: Dictionary) -> bool:
	var previous: Dictionary = Appearance.sanitize(profile.get("appearance",{}))
	var was_pending = profile_save_pending
	var prior_error = profile_save_error
	profile.appearance = Appearance.sanitize(data)
	if not save_profile():
		profile.appearance = previous
		profile_save_pending = was_pending
		profile_save_error = prior_error
		return false
	profile_changed.emit()
	return true

func set_setting(key: String, value: Variant) -> void:
	if not profile.settings.has(key):
		return
	profile.settings[key] = value
	save_profile()
	profile_changed.emit()
