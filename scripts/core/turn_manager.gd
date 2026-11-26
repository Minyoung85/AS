extends RefCounted
## 진영별로 번갈아 진행하는 턴 관리.

var sides: PackedStringArray
var current := 0
var turn := 1
var units: Array = []


func _init(p_sides: PackedStringArray) -> void:
	sides = p_sides


func current_side() -> String:
	return sides[current]


func units_of(side: String) -> Array:
	return units.filter(func(u): return u.side == side and u.is_alive())


func tiles_of(side: String) -> Array:
	return units_of(side).map(func(u): return u.pos)


func enemy_tiles_of(side: String) -> Array:
	return units.filter(func(u): return u.side != side and u.is_alive()).map(func(u): return u.pos)


func end_turn() -> void:
	current += 1
	if current >= sides.size():
		current = 0
		turn += 1
	for u in units_of(current_side()):
		u.moved = false
		u.attacked = false


## 살아있는 유닛이 있는 진영이 하나만 남으면 그 진영 이름, 아니면 ""
func winner() -> String:
	var alive: Array = []
	for s in sides:
		if not units_of(s).is_empty():
			alive.append(s)
	return alive[0] if alive.size() == 1 else ""
