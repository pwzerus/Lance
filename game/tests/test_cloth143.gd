extends "test_protection139.gd"
## Production contacts with the same attacker and line. Only the item varies.
func run():
	if not prepare139():return
	var wallet = 35+120
	var set_cost = 0
	for id in ["tunic_quilt139","hat_coif139"]:
		set_cost+=int(Catalogue.find(items,id).price)
	if set_cost!=wallet or int(Catalogue.find(items,"horse_bay").price)!=wallet:
		failures.append("Opening choice must fit first purse")
	for zone in ["body","flank","head"]:
		for speed in [320.0,400.0,480.0]:
			var damages = []
			var peak_pressure = -1.0
			for i in 6:
				var hit = measure139(zone,i,speed,"centre")
				var pressure = rows.back().pressure
				if peak_pressure<0:peak_pressure=pressure
				if absf(pressure-peak_pressure)>.01:failures.append("saddle impulse leaked")
				if i>0 and hit>=damages[-1]:failures.append([zone,i,"upgrade reversed"])
				if hit>100:failures.append("unexpected one-hit injury")
				damages.append(hit)
				if absf(measure139(zone,i,speed,"centre",-1)-hit)>.1:
					failures.append([zone,i,"unequal lanes"])
				await process_frame
			if speed==400 and damages[0]-damages[3]<5:
				failures.append([zone,"insufficient separation",damages])
	for v in ["block","graze","broken","swing"]:
		for i in 4:
			measure139("body",i,400.0,v)
			if rows.back().gain>0:failures.append(v)
			await process_frame
	finish139()
