extends SceneTree
## Authored event-copy cases only; not proof of a physical miss cause.
const Report=preload("res://scripts/ui/combat_report.gd")
var failures:Array[String]=[]
var rows:Array=[]
func _initialize()->void:call_deferred("run")
func expect(label:String,events:Array,contains:String,excludes:String="")->void:
	var actual=Report.next_action(events,false,{"winner":1,"reason":"terminal"})
	var passed=actual.contains(contains) and (excludes.is_empty() or not actual.contains(excludes))
	rows.append({"label":label,"events":events,"text":actual,"passed":passed})
	if not passed:failures.append(label)
func run()->void:
	var path=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):path=argument.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var shield={"type":"hit","attacker":1,"defender":0,"zone":"shield","impulse":60.0,"damage":2.0}
	var healthy={"type":"unseat","attacker":1,"defender":0,"zone":"shield","ko":true,"ko_reason":"impact","defender_hp_after":98.0}
	var cue="受击可能带偏枪线"
	expect("actual shield hit, no outgoing contact",[shield],cue,"对手先")
	expect("healthy shield unseat retains cautious explanation",[shield,healthy],cue,"导致")
	expect("unseat attribution is not a new hit",[healthy],"血量尚多",cue)
	var own={"type":"hit","attacker":0,"defender":1,"zone":"shield","impulse":40.0,"damage":0.0}
	expect("actual outgoing contact suppresses no-contact advice",[shield,own,healthy],"血量尚多",cue)
	var head={"type":"hit","attacker":1,"defender":0,"zone":"head","damage":100.0,"dead":true,"ko":true,"ko_reason":"fatal"}
	expect("head injury remains more specific",[shield,head],"头部受创",cue)
	var unstable=healthy.duplicate(true);unstable.unsteady=.7
	expect("documented unstable fall keeps priority",[shield,unstable],"重心不稳",cue)
	var recoil=healthy.duplicate(true);recoil.zone="lance"
	expect("weapon recoil fall keeps priority",[shield,recoil],"持枪反冲",cue)
	var seat=healthy.duplicate(true);seat.ko_reason="seat"
	expect("persistent support loss keeps priority",[shield,seat],"持续失衡",cue)
	var old=shield.duplicate(true);old.erase("type")
	expect("legacy untyped attribution is not telemetry",[old],"冲击仍会传给骑手",cue)
	var powerless=shield.duplicate(true);powerless.impulse=0.0
	expect("zero impulse does not explain disturbance",[powerless],"没有击中",cue)
	expect("empty match remains a general miss",[],"没有击中",cue)
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Authored semantic copy fixtures; no physical causality, GUI, OS-input or human-comprehension claim."},"\t"));file.close()
	quit(0 if failures.is_empty() else 1)
