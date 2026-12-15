extends "profile_result099.gd"
## Controlled autoplay comparison, favour repeated real falls without
## injecting contacts. The inherited driver normally increments the seed.
const FIXED_SEED135=87097

var max_jobs135=0
func probe()->void:
	super.probe()
	var b=watched.get_ref() if watched else null
	if not is_instance_valid(b) or not is_instance_valid(b.effects) or not "terminal_jobs135" in b.effects:return
	var fx=b.effects
	check(fx.terminal_jobs135==fx.terminal_joins135,"unjoined body step")
	max_jobs135=maxi(max_jobs135,fx.terminal_jobs135)

func prepare(battle, _seed_value:int)->void:
	super.prepare(battle,FIXED_SEED135)

func run()->void:
	await super.run()
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--folder="):continue
		var path=arg.trim_prefix("--folder=")+"/report.json"
		if not FileAccess.file_exists(path):return
		var report=JSON.parse_string(FileAccess.get_file_as_string(path))
		report.scope="Fixed-seed Main/Battle gameplay, normal results, repeated replay. No injected damage. Traces are diagnostic, not clean FPS runs."
		report.fixed_seed=FIXED_SEED135
		report.max_jobs=max_jobs135
		for row in report.matches:row.seed=FIXED_SEED135
		var out=FileAccess.open(path,FileAccess.WRITE)
		out.store_string(JSON.stringify(report))
		out.close()
