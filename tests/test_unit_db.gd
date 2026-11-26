extends RefCounted

const UnitDB = preload("res://scripts/core/unit_db.gd")


func _db() -> UnitDB:
	var db := UnitDB.new()
	db.load_json("res://data/units.json")
	return db


func test_loads_all_units(t) -> void:
	var db := UnitDB.new()
	t.check(db.load_json("res://data/units.json") == OK, "load ok")
	t.check(db.unit_ids().size() == 6, "6 units")


func test_every_unit_has_required_fields(t) -> void:
	var db := _db()
	for id in db.unit_ids():
		var u: Dictionary = db.get_raw(id)
		for key in ["name", "speed_road_kmh", "armor", "gun", "verified"]:
			t.check(u.has(key), "%s has %s" % [id, key])
		if u.has("upgrades_to"):
			t.check(db.has_unit(u["upgrades_to"]), "%s upgrade target exists" % id)


func test_movement_points(t) -> void:
	var db := _db()
	t.check(db.movement_points("t34_76_1941") == 7, "54km/h -> 7")
	t.check(db.movement_points("m4a3_75") == 5, "42km/h -> 5")


func test_sloped_armor(t) -> void:
	var db := _db()
	t.near(db.effective_armor_mm("t34_76_1941", "front"), 90.0, "45mm @60deg = 90mm")
	t.near(db.effective_armor_mm("m4a3_75", "side"), 38.0, "vertical plate unchanged")


func test_penetration_interpolation(t) -> void:
	var db := _db()
	t.near(db.penetration_mm("tiger1", 500), 110.0, "table value")
	t.near(db.penetration_mm("tiger1", 750), 105.0, "midpoint")
	t.near(db.penetration_mm("tiger1", 50), 120.0, "clamp low")
	t.near(db.penetration_mm("tiger1", 3000), 91.0, "clamp high")
