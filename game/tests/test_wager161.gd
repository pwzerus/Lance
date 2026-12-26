extends "test_rival160.gd"
## WAGER-161 rules. Headless, QA profile. Settlement and save checks, then a
## scripted comparison of plain and staked bouts. Not a playtest.

func fresh(coins: int, gear: Dictionary = {}) -> Dictionary:
	var p = state.default_profile()
	p.campaign_cleared = Rivals.numbers()
	p.coins = coins
	for slot in gear:
		p.owned.append(gear[slot])
		p.equipped[slot] = gear[slot]
	state.profile = p
	state.session_awarded.clear()
	return p

func settlement():
	var ids = {}
	for item in state.items: ids[item.id] = int(ids.get(item.id,0))+1
	check(ids.values().max()==1,"duplicate item id")
	out.prizes = {}
	for n in Rivals.numbers():
		var spec = Rivals.Spoils.TROPHIES[n]
		var prize = Rivals.trophy(state.items,n)
		var base = Catalogue.find(state.items,spec.base)
		check(prize.get("trophy161")==n and prize.slot==base.slot and not prize.has("family") and prize.award_only,"prize %d" % n)
		var better = 0
		var worse = 0
		for key in prize.stats:
			if typeof(prize.stats[key]) in [TYPE_INT,TYPE_FLOAT] and prize.stats[key]!=base.stats.get(key):
				check(spec.scale.has(key),"unlisted change %d %s" % [n,key])
				if (prize.stats[key]>base.stats[key])!=(key.ends_with("_kg")): better += 1
				else: worse += 1
		check(better==1 and worse==1,"not a trade %d %d/%d" % [n,better,worse])
		out.prizes[str(n)] = [prize.name,Rivals.stake_value(state.items,n)]
		var p = fresh(5000)
		check(state.purchase(prize.id)!="" and prize.id not in p.owned,"sold a keepsake")
		var level = Rivals.encounter(state.items,p,n,true)
		check(level.equipment[prize.slot]==prize.id and Rivals.encounter(state.items,p,n).equipment[prize.slot]!=prize.id,"does not ride with the stake")
	# Coins: floor, loss, draw, win, single payment.
	var need = Rivals.stake_value(state.items,5)
	check(Rivals.wager(state.items,fresh(need+99),5,"coins").is_empty(),"stake would empty the purse")
	check(Rivals.wager(state.items,fresh(need+100),5,"spoon").is_empty() and Rivals.wager(state.items,state.profile,5,"").is_empty(),"bad choice")
	check(Rivals.wager(state.items,state.default_profile(),5,"coins").is_empty(),"locked rival")
	var p = fresh(need+100)
	var bet = Rivals.wager(state.items,p,5,"coins")
	check(state.award_rival("d",5,0,{},bet).size()==2 and p.coins==need+100,"draw moved a stake")
	check(state.award_rival("l",5,-1,{},bet).lost_coins==need and p.coins==100,"coin loss")
	check(state.award_rival("l",5,-1,{},bet).is_empty() and p.coins==100,"charged twice")
	p.coins = 1000
	var gain = state.award_rival("w",5,1,{},bet)
	check(gain.trophy=="trophy161_gale" and p.coins==1000+gain.coins and "trophy161_gale" in p.owned,"coin win")
	check(Rivals.wager(state.items,p,5,"coins").is_empty(),"wager open after the keepsake is won")
	check(state.equip("trophy161_gale") and state.player_stats().lance_handling>1.2,"cannot wear keepsake")
	check(Rivals.wager(state.items,p,20,"lance").is_empty(),"keepsake staked elsewhere")
	state.load_profile()
	check("trophy161_gale" in state.profile.owned and state.profile.equipped.lance=="trophy161_gale","keepsake lost on reload")
	# Gear: starters refused, cheap refused, loss, fallback, reload, return.
	p = fresh(500)
	for slot in Rivals.STAKE_SLOTS: check(Rivals.wager(state.items,p,10,slot).is_empty(),"starter staked "+slot)
	p = fresh(500,{"armor":"eng_armor_0"})
	check(Rivals.wager(state.items,p,10,"armor").is_empty(),"cheap piece accepted")
	p = fresh(500,{"armor":"eng_armor_0"})
	p.owned.append("eng_armor_2")
	p.equipped.armor = "eng_armor_2"
	bet = Rivals.wager(state.items,p,10,"armor")
	check(bet.get("item")=="eng_armor_2","good piece refused")
	check(state.award_rival("g",10,-1,{},bet).lost_item=="eng_armor_2" and p.equipped.armor=="eng_armor_0" and "eng_armor_2" not in p.owned,"gear loss")
	check(p.coins==500 and Rivals.wager(state.items,p,10,"coins").is_empty(),"stake while he holds gear")
	check("宿敌" in state.purchase("eng_armor_2") and p.coins==500,"bought a held piece")
	state.load_profile()
	p = state.profile
	check(p.rivals160["10"].held=="eng_armor_2" and p.equipped.armor=="eng_armor_0","held lost on reload")
	check(state.award_rival("g2",10,-1,{}).size()==2 and p.rivals160["10"].held=="eng_armor_2","unstaked loss")
	check(state.award_rival("g3",10,1,{}).returned=="eng_armor_2" and "eng_armor_2" in p.owned and p.rivals160["10"].held=="","not returned")
	# Ransom, including a refused write.
	p = fresh(500,{"armor":"eng_armor_2"})
	state.award_rival("r",10,-1,{},Rivals.wager(state.items,p,10,"armor"))
	var price = Rivals.ransom(p.owned,Catalogue.find(state.items,"eng_armor_2"))
	check(price==310,"ransom %d" % price)
	p.coins = price-1
	check("还差" in state.ransom161(10) and p.rivals160["10"].held!="","ransom unpaid")
	p.coins = 500
	var good = state.save_path
	state.save_path = state.save_path.get_base_dir()+"/missing/qa_x.json"
	state.ransom161(10)
	check(state.profile.coins==500 and state.profile.rivals160["10"].held=="eng_armor_2" and "eng_armor_2" not in state.profile.owned,"failed ransom charged")
	state.save_path = good
	state.ransom161(10)
	check(state.profile.coins==190 and "eng_armor_2" in state.profile.owned and state.profile.rivals160["10"].held=="","ransom")
	check(state.ransom161(10)!="" and state.profile.coins==190,"ransom twice")
	# Family finishes: the second paint scheme is worth only its paint.
	p = fresh(500,{"shield":"fr_shield_2"})
	p.owned.append("it_shield_2")
	check(Rivals.wager(state.items,p,10,"shield").is_empty(),"paint accepted as a full shield")
	# Damaged saves never remove or duplicate anything.
	p = fresh(500,{"armor":"eng_armor_2"})
	for bad in ["eng_armor_2","shield_basic","trophy161_fox","nothing",7,null]:
		var raw = p.duplicate(true)
		raw.rivals160["10"] = {"wins":1,"held":bad}
		check(state.sanitize(raw).rivals160["10"].held=="","held "+str(bad))
	# The worst run cannot leave a rider without a complete kit.
	p = fresh(3000,{"armor":"eng_armor_4","helmet":"eng_helmet_4","shield":"eng_shield_4","lance":"eng_lance_long_4","horse":"horse_e4"})
	var turn = 0
	for n in Rivals.numbers():
		for choice in Rivals.STAKE_SLOTS+["coins"]:
			var worst = Rivals.wager(state.items,p,n,choice)
			if worst.is_empty(): continue
			turn += 1
			state.award_rival("x%d" % turn,n,-1,{},worst)
	for slot in p.equipped: check(p.equipped[slot] in p.owned and Catalogue.find(state.items,p.equipped[slot]).slot==slot,"no "+slot)
	check(p.coins>=100,"purse emptied")
	out.ruin = {"coins":p.coins,"equipped":p.equipped,"bets_lost":turn}
	check(state.sanitize(p).equipped==p.equipped,"ruined kit reload")

func run():
	state = root.get_node("GameState")
	if not state.save_path.contains("qa_"): quit(2); return
	var dir = ""
	var picked = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): dir = arg.trim_prefix("--folder=")
		if arg.begins_with("--rivals="): picked = Array(arg.trim_prefix("--rivals=").split(",")).map(func(v):return int(v))
	if dir=="" or DirAccess.dir_exists_absolute(dir): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	state.save_path = dir+"/qa_profile.json"
	state.backup_path = dir+"/qa_backup.json"
	settlement()
	var tally = {"plain":[0,0,0],"staked":[0,0,0]}
	for n in picked:
		var p = state.default_profile()
		p.campaign_cleared = [n]
		for aim_line in [0,1,2]:
			for staked in [false,true]:
				var row = bout(Rivals.encounter(state.items,p,n,staked),aim_line,1,n*100+7)
				tally["staked" if staked else "plain"][row.outcome+1] += 1
	out.tally = tally
	FileAccess.open(dir+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"out":out},"\t"))
	print("WAGER161 passed=",failures.is_empty()," ",failures.slice(0,20)," ",JSON.stringify(out))
	quit(0 if failures.is_empty() else 1)
