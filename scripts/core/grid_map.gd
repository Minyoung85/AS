extends RefCounted
## 사각 그리드 맵. 4방향 이동, 맨해튼 거리, 지형별 이동비용, ZOC(적 인접 칸 진입 시 정지).

## -1 = 진입 불가
const TERRAIN_COST := {
	"plain": 1,
	"road": 1,
	"city": 1,
	"forest": 2,
	"hill": 2,
	"water": -1,
}
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var width: int
var height: int
var _terrain: PackedStringArray


func _init(w: int, h: int, fill: String = "plain") -> void:
	width = w
	height = h
	_terrain = PackedStringArray()
	_terrain.resize(w * h)
	_terrain.fill(fill)


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func set_terrain(p: Vector2i, terrain: String) -> void:
	_terrain[p.y * width + p.x] = terrain


func get_terrain(p: Vector2i) -> String:
	return _terrain[p.y * width + p.x]


func move_cost(p: Vector2i) -> int:
	return TERRAIN_COST.get(get_terrain(p), -1)


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## 이동 가능한 칸 -> 소모 이동력. 시작 칸 포함.
## 적 칸은 통과 불가, 아군 칸은 통과 가능하지만 멈출 수 없음.
## 적에 인접한 칸(ZOC)에 들어가면 그 칸에서 이동이 끝난다.
func reachable(from: Vector2i, mp: int, enemy_tiles: Array, friendly_tiles: Array = []) -> Dictionary:
	var enemies := {}
	var zoc := {}
	for e in enemy_tiles:
		enemies[e] = true
		for d in DIRS:
			zoc[e + d] = true

	var best := {from: 0}
	var frontier: Array = [from]
	while not frontier.is_empty():
		var idx := 0
		for i in frontier.size():
			if best[frontier[i]] < best[frontier[idx]]:
				idx = i
		var cur: Vector2i = frontier.pop_at(idx)
		if cur != from and zoc.has(cur):
			continue
		for d in DIRS:
			var nxt: Vector2i = cur + d
			if not in_bounds(nxt) or enemies.has(nxt):
				continue
			var c := move_cost(nxt)
			if c < 0:
				continue
			var total: int = best[cur] + c
			if total > mp:
				continue
			if not best.has(nxt) or total < best[nxt]:
				best[nxt] = total
				frontier.append(nxt)

	for f in friendly_tiles:
		if f != from:
			best.erase(f)
	return best
