extends RefCounted

const UnitDB = preload("res://scripts/core/unit_db.gd")
const Combat = preload("res://scripts/core/combat.gd")


func _db() -> UnitDB:
	var db := UnitDB.new()
	db.load_json("res://data/units.json")
	return db


func test_kill_chance_curve(t) -> void:
	t.near(Combat.kill_chance(80, 100), 0.0, "ratio 0.8")
	t.near(Combat.kill_chance(100, 100), 0.5, "ratio 1.0")
	t.near(Combat.kill_chance(150, 100), 1.0, "ratio 1.5 capped")


func test_out_of_range(t) -> void:
	var db := _db()
	t.check(not Combat.preview(db, "tiger1", 0, "m4a3_75", 3, "front")["can_attack"], "3 tiles too far")
	t.check(not Combat.preview(db, "tiger1", 0, "m4a3_75", 0, "front")["can_attack"], "same tile")


func test_historical_matchups(t) -> void:
	var db := _db()
	var tiger_vs_sherman: float = Combat.preview(db, "tiger1", 0, "m4a3_75", 1, "front")["kill_per_shot"]
	var sherman_vs_tiger: float = Combat.preview(db, "m4a3_75", 0, "tiger1", 1, "front")["kill_per_shot"]
	var sherman_vs_tiger_side: float = Combat.preview(db, "m4a3_75", 0, "tiger1", 1, "side")["kill_per_shot"]
	t.check(tiger_vs_sherman > sherman_vs_tiger * 3.0, "Tiger dominates frontally")
	t.check(sherman_vs_tiger_side > sherman_vs_tiger * 3.0, "flanking matters")


func test_veterancy_improves_hit(t) -> void:
	var db := _db()
	var green: float = Combat.preview(db, "pz4_h", 0, "t34_76_1941", 1, "front")["hit"]
	var vet: float = Combat.preview(db, "pz4_h", 5, "t34_76_1941", 1, "front")["hit"]
	t.near(vet - green, 0.2, "5 vet levels = +20%")


func test_resolve_deterministic_with_seed(t) -> void:
	var db := _db()
	var a := RandomNumberGenerator.new()
	a.seed = 42
	var b := RandomNumberGenerator.new()
	b.seed = 42
	var r1 := Combat.resolve(db, "tiger1", 0, 10, "m4a3_75", 10, 1, "front", a)
	var r2 := Combat.resolve(db, "tiger1", 0, 10, "m4a3_75", 10, 1, "front", b)
	t.check(r1 == r2, "same seed same result")
	t.check(r1 >= 0 and r1 <= 10, "losses within strength")
	t.check(Combat.resolve(db, "tiger1", 0, 10, "m4a3_75", 2, 1, "front", a) <= 2, "capped by target strength")
