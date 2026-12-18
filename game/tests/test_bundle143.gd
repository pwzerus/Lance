extends SceneTree
## Read only the shipped PCK. This test checks dependencies, not _ready,
## drawing, OS input, or launching via the player's outer executable.

func _initialize():
	call_deferred("run")

func run():
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			output = arg.trim_prefix("--report=")
	var state = root.get_node("GameState")
	if output.is_empty() or FileAccess.file_exists(output) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or DisplayServer.get_name()!="headless":
		quit(2)
		return
	var failures := []
	var packed = load("res://scenes/main.tscn")
	var ui = load("res://scripts/ui/outfitter143.gd")
	var kits = load("res://scripts/core/outfit143.gd")
	var build = str(ProjectSettings.get_setting("application/config/version"))
	if packed == null or ui == null or kits == null:
		failures.append("missing scene or trial script")
	else:
		var entry = packed.instantiate()
		if entry.build_version != build or not entry.has_method("show_outfit143") or not entry.has_method("repeat_trial143"):
			failures.append("trial entry")
		entry.free()
		var profile = state.default_profile()
		var old = profile.duplicate(true)
		for key in ui.KEYS:
			var quote = kits.quote(state.items,profile,key)
			if quote.is_empty() or not ui.TITLES.has(key) or not ui.HINTS.has(key):
				failures.append(key)
		if profile!=old or ui.KEYS.size()!=4:
			failures.append("preview mutated profile or missing tab")
	for item in ["hat_straw139","hat_cone139","hat_hood139","hat_coif139","donkey_icon"]:
		var texture = load("res://assets/art/commons139/"+item+".png")
		if not texture is Texture2D or texture.get_width()<=0:
			failures.append(item)
	var file = FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"build":build,"passed":failures.is_empty(),"failures":failures}))
	file.close()
	print("BUNDLE143 ",build," ",failures)
	quit(0 if failures.is_empty() else 1)
