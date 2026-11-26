extends RefCounted
## 전투 맵 위의 유닛 1개. 카드 1장에서 만들어지며 전투가 끝나면 사라진다.

const MAX_STRENGTH := 10

var side: String
var unit_id: String
var veterancy: int
var pos: Vector2i
## 차체가 향한 방향. 정면/측면 피격 판정에 쓴다.
var facing := Vector2i(1, 0)
var strength: int = MAX_STRENGTH
var moved := false
var attacked := false


func _init(p_side: String, p_unit_id: String, p_veterancy: int, p_pos: Vector2i) -> void:
	side = p_side
	unit_id = p_unit_id
	veterancy = p_veterancy
	pos = p_pos


func is_alive() -> bool:
	return strength > 0
