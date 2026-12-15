extends "test_ladder132.gd"
## Same inputs, tiers and seeds as ladder132. Retain the transfer evidence
## rather than attributing every unseat to the most recent opponent contact.
func record(m,pass_id:int,hits:Array)->void:
	for e in m.drain_events():
		if e.type not in ["hit","unseat"]:continue
		var f=m.fighters[e.defender]
		var h={"side":e.get("attacker",-1),"defender":e.defender,"type":e.type,"pass_id":pass_id,"zone":e.zone,"damage":e.get("damage",0),
			"points":e.get("points",0),"glance":e.get("glanced",false),"broke":e.get("broke",false),"shield_broke":e.get("shield_broke",false),
			"time":m.time_elapsed,"lean":f.lean,"guard":f.guard,"strain":f.seat_strain,"arm":f.arm,"phase":fmod(f.gait_phase,TAU)}
		for key in ["impulse","body_load133","direct_load133","seat_impulse","shield_transfer","shield_supported134","speed","ko_reason","source","unsteady","ko_threshold","shield_after","impulse_ratio","combat_elevation"]:
			if e.has(key):h[key]=e[key]
		hits.append(h)
