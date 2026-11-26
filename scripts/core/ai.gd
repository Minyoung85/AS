extends RefCounted
## 단순한 적 AI. 유닛마다 "갈 수 있는 칸 중 가장 많이 격파할 수 있는 칸"으로 가서 공격한다.
## 공격할 수 있는 칸이 없으면 가장 가까운 적 쪽으로 전진한다.

const SquareGrid = preload("res://scripts/core/grid_map.gd")

## 거리 1칸 가까워지는 가치 대비 예상 격파 1대의 가치
const ATTACK_WEIGHT := 10.0


## {"target": 유닛, "score": 예상 격파 대수} 또는 빈 Dictionary
static func best_target_from(battle, u, pos: Vector2i) -> Dictionary:
	var best := {}
	for t in battle.targets_from(u, pos):
		var p: Dictionary = battle.preview_from(u, pos, t)
		var score: float = p["expected_losses"]
		if best.is_empty() or score > best["score"]:
			best = {"target": t, "score": score}
	return best


## 유닛 하나의 행동을 실행하고 무엇을 했는지 반환한다: moved_to, target, attack
static func act_unit(battle, u) -> Dictionary:
	var result := {}
	if not u.is_alive():
		return result
	var enemies: Array = battle.tm.enemy_tiles_of(u.side)
	if enemies.is_empty():
		return result

	var best_tile: Vector2i = u.pos
	var best_score := -INF
	for tile in battle.reachable_for(u).keys():
		var nearest := 999
		for e in enemies:
			nearest = mini(nearest, SquareGrid.distance(tile, e))
		var score: float = best_target_from(battle, u, tile).get("score", 0.0) * ATTACK_WEIGHT - nearest
		if score > best_score:
			best_score = score
			best_tile = tile

	if best_tile != u.pos and battle.move(u, best_tile):
		result["moved_to"] = best_tile
	var tgt := best_target_from(battle, u, u.pos)
	if tgt.has("target"):
		result["target"] = tgt["target"]
		result["attack"] = battle.attack(u, tgt["target"])
	return result
