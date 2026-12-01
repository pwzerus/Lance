extends "test_contact_mix106.gd"
## Actual muted AudioServer mix, including bounded paired landing bursts.
var landing_active117=false
var landing_index117=0
var landing_events117=[]
const LANDING117=[
	[.32,230.0],[.335,235.0],[.40,850.0],[.44,958.0],
	[.60,260.0],[.65,280.0],[.90,180.0],[.95,190.0],[1.25,110.0],[1.30,120.0]]

func fixture_cases() -> Array:
	var specs=super.fixture_cases()
	specs.append({"id":"07_double_landing_and_breaks","events":[hit("head",85,true,0),hit("body",85,true,1)],"ui":"win","duration":2.3,"landings":true})
	return specs

func record_case(spec:Dictionary) -> void:
	landing_active117=bool(spec.get("landings",false));landing_index117=0;landing_events117=[]
	await super.record_case(spec)
	if landing_active117:
		check(landing_events117.size()==LANDING117.size(),"Complete paired landing schedule")
		rows.append({"kind":"paired_ground_schedule","played":landing_events117,"scope":"Authored maximum-five-per-rider timing stress; production cue/limiter, not a physical collision replay."})
	landing_active117=false

func movement_probe106() -> void:
	super.movement_probe106()
	if not landing_active117 or movement_start106<0 or not recorder or not recorder.is_recording_active():return
	var elapsed=(Time.get_ticks_usec()-movement_start106)/1000000.0
	while landing_index117<LANDING117.size() and elapsed>=float(LANDING117[landing_index117][0]):
		var cue=battle_bank.landing_cue(float(LANDING117[landing_index117][1]))
		var limited=battle_bank.limit_contact_group([cue])
		for value in limited:battle_bank.play(value.cue,value.db,value.pitch)
		landing_events117.append({"actual_seconds":elapsed,"normal_equivalent_speed":LANDING117[landing_index117][1],"limited":limited})
		landing_index117+=1
