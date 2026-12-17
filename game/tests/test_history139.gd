extends "test_effort139.gd"
## Score and material damage belong to the first contact. A later event
## only contributes the physical result if it comes from that strike.
const Status139=preload("res://scripts/ui/combat_status098.gd")

func run():
	if not prepare139():return
	for side in [0,1]:
		for zone in ["body","flank","head","shield"]:
			for kind in ["impact","later","recoil","slip","other","prior","early","health"]:
				var hit={"type":"hit","pass":2,"zone":zone,"attacker":side,"defender":1-side,"points":3,
					"damage":39.5,"broke":true,"attaint":true,"shield_broke":zone=="shield",
					"ko_reason":"health","unconscious":true,"unseated":false,"ko":true}
				var fall={"type":"unseat","pass":2,"zone":zone,"attacker":side,"defender":1-side,"points":0,
					"damage":0.0,"broke":false,"unseated":true,"ko_reason":"impact"}
				match kind:
					"later":fall["pass"]=3
					"prior":fall["pass"]=1
					"recoil":fall.zone="lance"
					"other":fall.defender=side
					"slip":fall.ko_reason="slip"
					"health":fall.unseated=false
				var entries=[fall,hit] if kind=="early" else [hit,fall]
				var before=entries.duplicate(true)
				var summary=Status139.history_hit139(entries,side,2)
				var text=Status139.contact_text(summary)
				if bool(summary.unseated)!=(kind=="impact") or entries!=before or summary.broke!=hit.broke or summary.points!=hit.points or summary.damage!=hit.damage:
					failures.append([side,zone,kind,"source or points"])
				if ("击落" in text)!=(kind=="impact") or "断枪" not in text:
					failures.append([side,zone,kind,"description",text])
				if not Status139.history_hit139(entries,1-side,2).is_empty():
					failures.append([side,zone,kind,"phantom hit"])
				rows.append([side,zone,kind,text])
	var report=preload("res://scripts/ui/combat_report.gd")
	var player={"type":"hit","attacker":0,"defender":1,"pass":1,"mount_at_contact139":0.0,"zone":"body","damage":40}
	var enemy={"type":"hit","attacker":1,"defender":0,"pass":2,"mount_at_contact139":0.0,"guard_arm_at_contact139":20,"zone":"body","damage":35,"guard_moving139":true}
	if "马力已耗尽" not in report.effort_advice139([player]):failures.append("missed exhausted mount")
	if "盾臂疲劳" not in report.effort_advice139([player,enemy]):failures.append("moving guard")
	for patch in [{"guard_moving139":false},{"zone":"shield"},{"glanced":true},{"type":"unseat"},{"guard_arm_at_contact139":95}]:
		var ignored=enemy.duplicate()
		ignored.merge(patch,true)
		if not report.effort_advice139([ignored]).is_empty():failures.append(["false advice",patch])
	finish139()
