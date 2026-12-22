extends "test_pace139.gd"
## The same campaign opponent, delay, aim, guard, equipment and seed.
## Change only the player's spur schedule. Save the paired blocks.
var schedules=["late","burst","early"]
var block=[]
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--pair156":schedules=["late","burst"]
	await super.run()

func play(n:int,option:int,campaign:bool)->Dictionary:
	block=[]
	for schedule in schedules:
		policy139=schedule
		var game=super.play(n,option,campaign)
		game.tracks=live156.result.get("pace155",[])
		if game.tracks.is_empty():failures.append("missing pace data")
		block.append(game)
		print("TEMPO156 ",option," ",n," ",schedule," ",game.winner," ",game.passes," ",snappedf(game.seconds,.1))
	return {"option":option,"seed":n,"games":block}

var live156
func make_match137(mode,player,enemy,random_seed):
	live156=super.make_match137(mode,player,enemy,random_seed)
	return live156
