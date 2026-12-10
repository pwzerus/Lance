extends "test_feel120_play.gd"
## Exercise the actual review menu and dressed horse in an isolated match.
func fixture_equipment120()->Dictionary:
	var kit=super.fixture_equipment120()
	kit.caparison="caparison_linen"
	return kit
