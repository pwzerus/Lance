extends "test_perf136.gd"
## Track repeat matches without keeping old Battles alive. The supervising
## launcher measures process memory separately from these renderer counters.
var retired142: Array[WeakRef] = []
var snapshots142: Array = []
var due142 := 0
var rounds142 := 0
var released142 := 0

func prepare(battle, seed_value: int) -> void:
	if watched136 != null:
		retired142.append(watched136)
	super.prepare(battle, seed_value)
	rounds142 += 1
	# Give queue_free and the render thread time to retire the previous scene.
	due142 = Time.get_ticks_msec() + 1500
	if not process_frame.is_connected(sample142):
		process_frame.connect(sample142)

func sample142() -> void:
	var now := Time.get_ticks_msec()
	if now < due142:
		return
	due142 = now + 2000
	for old in retired142:
		if old.get_ref() == null:
			released142 += 1
		else:
			check(false, "Previous Battle still alive in match %d" % rounds142)
	retired142.clear()
	if snapshots142.size() < 480:
		snapshots142.append({
			"ms": now, "match": rounds142,
			"nodes": get_node_count(),
			"textures": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
			"buffers": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
			"video": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
		})

func run() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			path = arg.trim_prefix("--folder=") + "/report.json"
	await super.run()
	if not FileAccess.file_exists(path):
		return
	var report = JSON.parse_string(FileAccess.get_file_as_string(path))
	report.memory142 = {
		"adapter": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"matches_started": rounds142, "old_battles_released": released142,
		"awaiting_grace_period": retired142.size(), "samples": snapshots142
	}
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify(report))
	out.close()
