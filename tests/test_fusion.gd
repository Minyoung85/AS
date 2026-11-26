extends RefCounted

const UnitDB = preload("res://scripts/core/unit_db.gd")
const Card = preload("res://scripts/cards/card.gd")
const Fusion = preload("res://scripts/cards/fusion.gd")


func _db() -> UnitDB:
	var db := UnitDB.new()
	db.load_json("res://data/units.json")
	return db


func test_merge_same_unit(t) -> void:
	var a := Card.new(1, "m4a3_75", 1)
	var b := Card.new(2, "m4a3_75", 0)
	t.check(Fusion.can_merge(a, b), "same unit merges")
	var c := Fusion.merge(a, b, 3)
	t.check(c.unit_id == "m4a3_75" and c.veterancy == 2, "vet = max + 1")


func test_cannot_merge_different_or_self(t) -> void:
	var a := Card.new(1, "m4a3_75")
	t.check(not Fusion.can_merge(a, Card.new(2, "tiger1")), "different units")
	t.check(not Fusion.can_merge(a, a), "same card")


func test_merge_caps_at_max(t) -> void:
	var a := Card.new(1, "tiger1", Card.MAX_VET)
	t.check(not Fusion.can_merge(a, Card.new(2, "tiger1", Card.MAX_VET)), "max vet cannot merge")
	var c := Fusion.merge(Card.new(3, "tiger1", 4), Card.new(4, "tiger1", 4), 5)
	t.check(c.veterancy == Card.MAX_VET, "capped")


func test_upgrade_follows_history(t) -> void:
	var db := _db()
	var rookie := Card.new(1, "t34_76_1941", 2)
	t.check(not Fusion.can_upgrade(db, rookie), "needs vet 3")
	var vet := Card.new(2, "t34_76_1941", 4)
	t.check(Fusion.can_upgrade(db, vet), "vet 4 can upgrade")
	var up := Fusion.upgrade(db, vet, 3)
	t.check(up.unit_id == "t34_85", "T-34/76 -> T-34-85")
	t.check(up.veterancy == 2, "loses 2 vet retraining")


func test_no_upgrade_for_final_variant(t) -> void:
	t.check(not Fusion.can_upgrade(_db(), Card.new(1, "tiger1", 5)), "Tiger has no successor yet")


func test_card_roundtrip(t) -> void:
	var c := Card.new(7, "pz4_h", 3)
	var d: Card = Card.from_dict(c.to_dict())
	t.check(d.uid == 7 and d.unit_id == "pz4_h" and d.veterancy == 3, "save/load")
