extends "test_body_groups_current123.gd"
## Pair the archived body with the working solver on the same 120 Hz inputs.
## This reuses the full-state, event and ownership checks of CURRENT_GROUPS.
## CPU time excludes comparisons, but it does not measure rendered FPS.
class Candidate136:
	extends "res://scripts/visual/rider_body114.gd"

	func profile_summary123()->Dictionary:
		return {"instrumented":false}

func run()->void:
	var args=OS.get_cmdline_user_args()
	var source=""
	var ids:Array[int]=[]
	for arg in args:
		if arg.begins_with("--reference="):source=arg.trim_prefix("--reference=")
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--ids="):
			for value in arg.trim_prefix("--ids=").split(","):
				if not value.is_valid_int() or int(value)<0 or ids.has(int(value)):
					quit(2)
					return
				ids.append(int(value))
	if ids.is_empty():ids.assign(SHARED_IDS123)
	if not "--test-profile" in args or not root.get_node("GameState").save_path.contains("qa_") or source.is_empty() or not FileAccess.file_exists(source) or report_path.is_empty() or FileAccess.file_exists(report_path) or FileAccess.file_exists(report_path+".partial"):
		quit(2)
		return
	reference123=load(source)
	candidate123=Candidate136
	if reference123==null or not reference123.can_instantiate():
		quit(2)
		return
	var original=reference123.new()
	for field in original.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			body_fields123.append(str(field.name))
	for id in ids:
		shared_case123(id,root.get_node("GameState").items)
		var result=rows123.back()
		var timing=result.advance_cpu_us
		# The parent names its second solver "instrumented". This test
		# runs the real candidate without timers inside the constraints.
		result.advance_cpu_us={"reference":timing.reference,"current":timing.instrumented,"ratio":timing.ratio}
		result.scope="Paired 120 Hz solver regression with complete state checks on every tick. Rest time is recorded separately."
		if not save136(report_path+".partial",false):
			quit(2)
			return
		if not failures.is_empty():break
		await process_frame
	if not save136(report_path,rows123.size()==ids.size()):
		quit(2)
		return
	print("FALL136 ",rows123.size()," pairs, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func save136(path:String,done:bool)->bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify({"rows":rows123,"passed":done and failures.is_empty(),
		"failures":failures,"complete":done,"reference_sha256":FileAccess.get_sha256(reference123.resource_path),
		"candidate_sha256":FileAccess.get_sha256("res://scripts/visual/rider_body114.gd")}))
	file.close()
	return true
