extends "test_effort139.gd"
## Reproduce the vintage 065 long-lane simulation alongside ordinary track
## positions. A run with no contacts must keep both riders mounted.
func audit139(horse:String, span:float,hz:int):
	var stats=Catalogue.stats(items,{"horse":horse})
	stats.helmet_tier=0
	stats.armor_tier=0
	var m=M.new("arena",stats,stats,5001)
	m.phase="charge"
	m.fighters[0].x=-span
	m.fighters[1].x=span
	var dt=1.0/hz
	var elapsed=0
	var peak=0.0
	for tick in 3*hz:
		m.set_controls(0,-.08,0,true,dt,.43)
		m.set_controls(1,-.08,0,false,dt,.43)
		m.step(dt)
		elapsed+=1
		peak=maxf(peak,absf(m.fighters[0].seat_offset))
		if m.phase!="charge": break
	var state=[horse,span,hz,float(elapsed)/hz,m.phase,peak,m.fighters[0].unseated,m.fighters[1].unseated]
	if span>50000:
		coverage.append(state)
	else:
		rows.append(state)
		if m.phase!="charge" or m.fighters[0].acted or m.fighters[1].acted:
			failures.append(state)

func run():
	if not prepare139():return
	for id in ["horse_bay","horse_courser","horse_steady"]:
		for span in [900000,22000,2200]:
			audit139(id,span,60)
			await process_frame
		for hz in [30,120]:
			audit139(id,2200,hz)
			await process_frame
	finish139()
