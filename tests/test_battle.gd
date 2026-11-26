extends RefCounted

const UnitDB = preload("res://scripts/core/unit_db.gd")
const Battle = preload("res://scripts/core/battle.gd")
const AI = preload("res://scripts/core/ai.gd")


func _db() -> UnitDB:
	var db := UnitDB.new()
	db.load_json("res://data/units.json")
	return db


func _battle(units: Array, map: Array = [".......", ".......", "......."]) -> Battle:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return Battle.from_scenario(_db(), {"sides": ["blue", "red"], "map": map, "units": units}, rng)


func _u(side: String, id: String, x: int, y: int, fx: int = 1) -> Dictionary:
	return {"side": side, "unit_id": id, "x": x, "y": y, "fx": fx, "fy": 0}


func test_demo_scenario_is_valid(t) -> void:
	var f := FileAccess.open("res://data/scenarios/demo.json", FileAccess.READ)
	var s: Dictionary = JSON.parse_string(f.get_as_text())
	var w: int = s["map"][0].length()
	for row in s["map"]:
		t.check(row.length() == w, "row width %d" % row.length())
		for ch in row:
			t.check(Battle.TERRAIN_CHARS.has(ch), "known terrain char '%s'" % ch)
	var b: Battle = Battle.from_scenario(_db(), s, RandomNumberGenerator.new())
	for u in b.tm.units:
		t.check(b.grid.in_bounds(u.pos), "unit in bounds")
		t.check(b.grid.move_cost(u.pos) > 0, "unit on passable tile")


func test_hit_facing(t) -> void:
	var right := Vector2i(1, 0)
	t.check(Battle.hit_facing(Vector2i(2, 2), right, Vector2i(4, 2)) == "front", "attacker ahead")
	t.check(Battle.hit_facing(Vector2i(2, 2), right, Vector2i(2, 3)) == "side", "attacker beside")
	t.check(Battle.hit_facing(Vector2i(2, 2), right, Vector2i(0, 2)) == "side", "attacker behind")


func test_move_rules(t) -> void:
	var b := _battle([_u("blue", "m4a3_75", 0, 1), _u("red", "pz4_h", 6, 1, -1)])
	var u = b.tm.units[0]
	t.check(b.move(u, Vector2i(2, 1)), "move ok")
	t.check(u.facing == Vector2i(1, 0), "faces move direction")
	t.check(not b.move(u, Vector2i(3, 1)), "cannot move twice")
	var red = b.tm.units[1]
	t.check(not b.move(red, Vector2i(5, 1)), "not red's turn")


func test_attack_and_counter(t) -> void:
	var b := _battle([_u("blue", "tiger1", 2, 1), _u("red", "m4a3_75", 3, 1, -1)])
	var tiger = b.tm.units[0]
	var sherman = b.tm.units[1]
	var r := b.attack(tiger, sherman)
	t.check(r.has("losses"), "attack resolved")
	t.check(sherman.strength == 10 - r["losses"], "losses applied")
	t.check(tiger.strength == 10 - r["counter"], "counter applied")
	t.check(tiger.attacked and tiger.moved, "attacker done")
	t.check(b.attack(tiger, sherman).is_empty(), "cannot attack twice")


func test_flank_preview_better(t) -> void:
	var b := _battle([_u("blue", "m4a3_75", 0, 0), _u("red", "tiger1", 3, 1, -1)])
	var sherman = b.tm.units[0]
	var tiger = b.tm.units[1]
	var front := b.preview_from(sherman, Vector2i(2, 1), tiger)
	var flank := b.preview_from(sherman, Vector2i(3, 0), tiger)
	t.check(front["facing"] == "front" and flank["facing"] == "side", "facings")
	t.check(flank["expected_losses"] > front["expected_losses"], "flank is better")


func test_ai_advances_and_attacks(t) -> void:
	var b := _battle([_u("blue", "m4a3_75", 0, 1), _u("red", "tiger1", 5, 1, -1)])
	b.end_turn()
	var tiger = b.tm.units[1]
	var r := AI.act_unit(b, tiger)
	t.check(r.has("attack"), "tiger reaches and attacks")
	t.check(tiger.attacked, "tiger used its action")


func test_ai_full_game_terminates(t) -> void:
	var f := FileAccess.open("res://data/scenarios/demo.json", FileAccess.READ)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var b: Battle = Battle.from_scenario(_db(), JSON.parse_string(f.get_as_text()), rng)
	var turns := 0
	while b.winner() == "" and turns < 200:
		for u in b.tm.units_of(b.tm.current_side()):
			AI.act_unit(b, u)
		b.end_turn()
		turns += 1
	t.check(b.winner() != "", "AI vs AI ends with a winner (turns=%d)" % turns)
