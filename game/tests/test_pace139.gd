extends "test_paired137.gd"
## Same imperfect, delayed player as the campaign ladder. Only the timing
## of the spur changes. There is no arbitrary speed, aim, damage or AI edit.
class PaceMatch extends "res://scripts/core/joust_match.gd":
	var policy="held"
	var reads=[]
	var pass_seen=0
	var early_clock=0.0
	var charge_clock=0.0
	var lowest=100.0
	var top_speed=0.0
	var urges=0.0
	func set_controls(index:int,aim:float,lean:float,boost:bool,delta:float,guard:float=-1.0)->void:
		if index==0 and phase=="charge":
			if pass_seen!=pass_number:
				charge_clock=0.0
				early_clock=0.0
				lowest=100.0
				top_speed=0.0
				urges=0.0
				pass_seen=pass_number
			var player=fighters[0]
			var gap=float(fighters[1].x)-float(player.x)
			charge_clock+=delta
			if player.stamina<55 and early_clock==0:early_clock=charge_clock
			match policy:
				"trot":boost=false
				"late":boost=gap<1650
				"early":boost=gap<2700
				"burst":boost=(early_clock==0 and charge_clock<1.4) or gap<1580
				"last":boost=gap<740
			# Release after passing with the paced strategies. Continuous
			# urging stays engaged all the way to the end of the track.
			if policy!="held" and (gap<=0 or player.acted):boost=false
			lowest=minf(lowest,player.stamina)
			top_speed=maxf(top_speed,player.speed)
			if boost:urges+=delta
			if gap<lance_length(player)+90.0 and reads.size()<pass_number:
				reads.append({"pass":pass_number,"reserve":player.stamina,"low":lowest,"speed":player.speed,"top":top_speed,"ai_speed":fighters[1].speed,"ai_reserve":fighters[1].stamina,"shield_arm":player.get("guard_arm",player.arm),"time":charge_clock,"urged":urges})
		super.set_controls(index,aim,lean,boost,delta,guard)

var policy139="held"
var mount139=""
var dressed139=""
var current139

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--policy="):policy139=arg.trim_prefix("--policy=")
		if arg.begins_with("--mount="):mount139=arg.trim_prefix("--mount=")
		if arg.begins_with("--dress="):dressed139=arg.trim_prefix("--dress=")
	if policy139 not in ["held","late","early","burst","last","trot"] or dressed139 not in ["","old","padded"]:
		quit(2)
		return
	await super.run()

func make_match137(mode,player,enemy,random_seed):
	var stats=player.duplicate(true)
	if not dressed139.is_empty():
		var kit=state.default_profile().equipped
		if dressed139=="old":kit.merge({"helmet":"helm_nasal","armor":"mail_basic","horse":"horse_bay"},true)
		else:kit.merge({"helmet":"hat_coif139","armor":"tunic_quilt139","horse":"horse_bay"},true)
		stats=Catalogue.stats(state.items,kit)
	if not mount139.is_empty():
		var item=Catalogue.find(state.items,mount139)
		if item.get("slot")!="horse":
			failures.append("invalid mount")
		else:
			stats.erase("capacity_kg")
			stats.merge(item.stats,true)
	current139=PaceMatch.new(mode,stats,enemy,random_seed)
	current139.policy=policy139
	return current139

func play(n:int,option:int,campaign:bool)->Dictionary:
	var row=super.play(n,option,campaign)
	var stats:Dictionary=current139.fighters[0].stats
	row.policy=policy139
	row.mount=mount139
	row.dress=dressed139
	row.coat=stats.get("horse_coat","")
	row.reads=current139.reads
	if current139.pair_wait_errors123!=0:failures.append("body worker failure")
	current139=null
	return row
