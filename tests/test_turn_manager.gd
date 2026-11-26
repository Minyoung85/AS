extends RefCounted

const TurnManager = preload("res://scripts/core/turn_manager.gd")
const BattleUnit = preload("res://scripts/core/battle_unit.gd")


func _setup() -> TurnManager:
	var tm := TurnManager.new(PackedStringArray(["blue", "red"]))
	tm.units.append(BattleUnit.new("blue", "m4a3_75", 0, Vector2i(0, 0)))
	tm.units.append(BattleUnit.new("red", "pz4_h", 0, Vector2i(5, 0)))
	return tm


func test_turn_cycle(t) -> void:
	var tm := _setup()
	t.check(tm.current_side() == "blue" and tm.turn == 1, "blue starts")
	tm.end_turn()
	t.check(tm.current_side() == "red" and tm.turn == 1, "red second")
	tm.end_turn()
	t.check(tm.current_side() == "blue" and tm.turn == 2, "turn 2")


func test_actions_reset_for_new_side(t) -> void:
	var tm := _setup()
	tm.units[0].moved = true
	tm.end_turn()
	tm.end_turn()
	t.check(not tm.units[0].moved, "blue unit refreshed")


func test_enemy_tiles(t) -> void:
	var tm := _setup()
	t.check(tm.enemy_tiles_of("blue") == [Vector2i(5, 0)], "red position")


func test_winner(t) -> void:
	var tm := _setup()
	t.check(tm.winner() == "", "no winner yet")
	tm.units[1].strength = 0
	t.check(tm.winner() == "blue", "blue wins")
