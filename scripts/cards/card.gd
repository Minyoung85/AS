extends RefCounted
## 플레이어가 소유한 유닛 카드 1장. 병기 제원은 unit_id로 UnitDB에서 찾는다.
## 카드가 바꾸는 것은 "승무원 숙련도"뿐이다. 장갑, 관통력 같은 병기 성능은 실제 제원 그대로 둔다.

const MAX_VET := 5

var uid: int
var unit_id: String
var veterancy: int


func _init(p_uid: int, p_unit_id: String, p_veterancy: int = 0) -> void:
	uid = p_uid
	unit_id = p_unit_id
	veterancy = clampi(p_veterancy, 0, MAX_VET)


func to_dict() -> Dictionary:
	return {"uid": uid, "unit_id": unit_id, "veterancy": veterancy}


static func from_dict(d: Dictionary):
	return load("res://scripts/cards/card.gd").new(int(d["uid"]), d["unit_id"], int(d["veterancy"]))
