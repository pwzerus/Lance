extends "test_pace139.gd"
## One mount, guard and lance. Change only the two trial slots between pairs.
const Wardrobe=preload("res://scripts/core/outfit143.gd")
var current_key=""
func make_match137(mode,player,enemy,random_seed):
	var gear=state.default_profile().equipped.duplicate()
	gear.horse="horse_bay"
	gear.shield="eng_shield_3"
	gear.lance="eng_lance_light_2"
	for id in Wardrobe.KITS[current_key]:
		var piece=Catalogue.find(state.items,id)
		gear[piece.slot]=id
	var actual=Catalogue.stats(state.items,gear)
	if actual.armor_art!=gear.armor or actual.helmet_art!=gear.helmet:failures.append(current_key)
	return super.make_match137(mode,actual,enemy,random_seed)

func play(n:int,option:int,campaign:bool)->Dictionary:
	var games=[]
	for variant in ["courier","dyer","scout","scale","falcon","dawn"]:
		current_key=variant
		var game=super.play(n,option,campaign)
		game.outfit=variant
		games.append(game)
		print("CAMPAIGN158 ",option," ",n," ",variant," ",game.winner," ",game.passes)
	return {"level":option,"seed":n,"games":games}
