extends SceneTree

const Catalogue = preload("res://scripts/core/catalogue.gd")
const Art = preload("res://scripts/visual/equipment_art.gd")


func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var items = Catalogue.load_items()
	var failures: Array = []
	var main = load("res://scripts/main.gd").new()
	var names: Dictionary = {}
	for item in items:
		if item.slot!="lance" or not item.has("lance_type") or item.has("trophy161"): continue
		if names.has(item.name) or "初级" in str(item.name): failures.append(item.id)
		names[item.name]=true
	if names.size()!=72: failures.append("regional lance count")
	var starter = Catalogue.find(items,"mail_basic")
	var surcoat = Catalogue.find(items,"eng_armor_1")
	if starter.stats.armor_kg!=12.5 or starter.stats.armor!=0.1: failures.append("starter balance")
	if starter.stats.armor_art==surcoat.stats.armor_art: failures.append("duplicate starter silhouette")
	if not surcoat.get("shared_form",false): failures.append("legacy appearance notice")
	var png = str(Art.descriptor(starter.stats,"armor").get("image_path",""))
	# The player loads the imported texture. An exported PCK has no loose
	# PNG to open with Image.load_from_file. Keep the source check in editor.
	var texture = load(png) as Texture2D
	if texture==null or texture.get_size()!=Vector2(114,132): failures.append("starter texture")
	if OS.has_feature("editor"):
		var raster = Image.load_from_file(ProjectSettings.globalize_path(png))
		if raster==null or raster.get_size()!=Vector2i(114,132): failures.append("starter raster")
	for id in ["eng_lance_light_0","eng_lance_long_0","eng_lance_stout_0","eng_armor_1","mail_basic","eng_helmet_0","hat_straw139","hat_cone139","hat_hood139","hat_coif139","tunic_linen139","tunic_wool139","tunic_leather139","tunic_quilt139"]:
		var card = Button.new()
		var item = Catalogue.find(items,id)
		main._fill_armory_card(card,item)
		var labels: Array[String] = []
		for child in card.get_children():
			if child is Label: labels.append(child.text)
		var words = " ".join(labels)
		var required: Array = {"lance":["枪长","调枪","伤害"],"armor":["重量","防护"],"helmet":["视野","防护"]}[item.slot]
		for phrase in required:
			if phrase not in words: failures.append(id+" missing "+phrase)
		card.free()
	main.free()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			var report=FileAccess.open(arg.trim_prefix("--report="),FileAccess.WRITE)
			report.store_string(JSON.stringify({"passed":failures.is_empty(),"lances":names.size(),"failures":failures}))
			report.close()
	quit(0 if failures.is_empty() else 1)
