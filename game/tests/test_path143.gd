extends "test_pace139.gd"
## Compare choices with the same delayed inputs and seed schedules on both
## versions. Only the rider loadout varies. Both sets are ordinary catalogue IDs.
var path143 := "starter"
var options143 := {
	"starter": {},
	"speed": {"horse":"horse_bay"},
	"guard": {"armor":"tunic_quilt139","helmet":"hat_coif139"},
	"both": {"armor":"tunic_quilt139","helmet":"hat_coif139","horse":"horse_bay"},
	"light": {"armor":"tunic_wool139","helmet":"hat_cone139"},
	"vest": {"armor":"tunic_leather139","helmet":"hat_hood139"}
}
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--path143="):path143=arg.trim_prefix("--path143=")
	if not options143.has(path143):quit(2);return
	await super.run()

func make_match137(mode,player,enemy,random_seed):
	var kit=state.default_profile().equipped
	kit.merge(options143[path143],true)
	var actual=Catalogue.stats(state.items,kit)
	return super.make_match137(mode,actual,enemy,random_seed)

func play(n:int,option:int,campaign:bool)->Dictionary:
	var row=super.play(n,option,campaign)
	row.path143=path143
	return row
