extends "test_rules115.gd"
## Controlled compliance experiment, not a natural match. Same integrated
## impulse and real mounted solver; changing the pulse duration is fixture-only.
func run115()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):report=arg.trim_prefix("--report=")
	if report.is_empty() or FileAccess.file_exists(report) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND")=="":quit(2);return
	items=Catalogue.load_items()
	var rows=[]
	for facing in [1,-1]:
		for lean in [0.0,.55]:
			for impulse in [0.0,20.0,40.0,70.0]:
				for duration in [.045,.09,.14]:
					var m=prepare115(0,facing);var f:Dictionary=m.fighters[1];var rider=m.bodies115[1]
					f.lean=lean
					for tick in range(120):advance115(m,1.0/120.0)
					check(not rider.detached,"Stable warmup "+str([facing,lean]))
					var point=Model.shield_position(f)
					rider.queue_hit({"zone":"shield","position":point,"impulse":impulse,"direction":-facing,"impulse_axis115":Vector2(-facing,0),"attacker":0})
					# Baseline implementation divides each slice by CONTACT_TIME.
					# Scale the pulse density so the integral is identical at each T.
					for pending in rider.pending:
						pending.remaining=duration
						pending.impulse*=Model.Mounted115.CONTACT_TIME/duration
					var detached=-1.0;var peak=0.0;var traces=[]
					for tick in range(360):
						advance115(m,1.0/120.0)
						peak=maxf(peak,absf(float(f.seat_offset)))
						if tick%12==0:traces.append({"time":(tick+1)/120.0,"seat_offset":f.seat_offset,"support":f.seat_support,"pelvis":rider.body.pelvis_x,"theta":rider.body.theta,"contacts":rider.body.support_contacts115.keys()})
						if rider.detached:detached=(tick+1)/120.0;break
					rows.append({"facing":facing,"lean":lean,"impulse":impulse,"duration":duration,"detached":detached,"peak_offset":peak,"trace":traces})
					FileAccess.open(report+".partial",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures},"\t"))
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Controlled shield pulse with conserved integrated impulse; no damage, AI, natural-sweep or difficulty acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)
