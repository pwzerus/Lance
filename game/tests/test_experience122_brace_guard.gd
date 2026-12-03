extends "res://tests/test_experience122_guard.gd"
## Same separated guard matrix and acceptance gates, with finite forward brace.
## The opposing noncombat fixture remains unchanged; no forces are injected.
const BRACE_LEAN122 = .66

func step_guard(model: JoustMatch, index: int, guard: float, gallop: bool) -> void:
	model.set_controls(index,-.08,BRACE_LEAN122,gallop,DT,guard)
	model.set_controls(1-index,-.68,0.0,false,DT,.5)
	model.step(DT)
	for event in model.drain_events():
		check(event.get("type","")!="hit","Separated guard probe received a combat hit")

func observation(model: JoustMatch, index: int) -> Dictionary:
	var result = super.observation(model,index)
	result.requested_lean=BRACE_LEAN122
	result.actual_lean=float(model.fighters[index].lean)
	return result

func write_report() -> void:
	report.brace_guard122={"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_brace_guard.gd"),
		"parent_driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_guard.gd"),
		"requested_lean":BRACE_LEAN122,
		"scope":"Only the tested rider's finite lean input changes from 0 to .66. Original 40-degree guard-face error, high-guard head coverage, bounded angular-step and support gates are inherited unchanged. No combat or human-play claim."}
	super.write_report()
