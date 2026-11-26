extends RefCounted
## 전투 1판의 상태와 규칙. 화면(scenes/)과 AI는 이 파일의 함수만 호출한다.

const UnitDB = preload("res://scripts/core/unit_db.gd")
const SquareGrid = preload("res://scripts/core/grid_map.gd")
const Combat = preload("res://scripts/core/combat.gd")
const TurnManager = preload("res://scripts/core/turn_manager.gd")
const BattleUnit = preload("res://scripts/core/battle_unit.gd")

## 시나리오 맵 문자 → 지형
const TERRAIN_CHARS := {
	".": "plain",
	"=": "road",
	"C": "city",
	"F": "forest",
	"H": "hill",
	"~": "water",
}

var db: UnitDB
var grid: SquareGrid
var tm: TurnManager
var rng: RandomNumberGenerator


func _init(p_db: UnitDB, p_grid: SquareGrid, p_tm: TurnManager, p_rng: RandomNumberGenerator) -> void:
	db = p_db
	grid = p_grid
	tm = p_tm
	rng = p_rng


static func from_scenario(p_db: UnitDB, scenario: Dictionary, p_rng: RandomNumberGenerator):
	var rows: Array = scenario["map"]
	var g := SquareGrid.new(rows[0].length(), rows.size())
	for y in rows.size():
		for x in rows[y].length():
			g.set_terrain(Vector2i(x, y), TERRAIN_CHARS[rows[y][x]])
	var t := TurnManager.new(PackedStringArray(scenario["sides"]))
	for u in scenario["units"]:
		var bu := BattleUnit.new(u["side"], u["unit_id"], int(u.get("veterancy", 0)),
				Vector2i(int(u["x"]), int(u["y"])))
		bu.facing = Vector2i(int(u.get("fx", 1)), int(u.get("fy", 0)))
		t.units.append(bu)
	return load("res://scripts/core/battle.gd").new(p_db, g, t, p_rng)


func unit_at(p: Vector2i) -> BattleUnit:
	for u in tm.units:
		if u.is_alive() and u.pos == p:
			return u
	return null


func can_act(u: BattleUnit) -> bool:
	return u.is_alive() and u.side == tm.current_side()


## 이동 가능한 칸 → 소모 이동력. 이미 움직였거나 공격했다면 현재 칸만 반환한다.
func reachable_for(u: BattleUnit) -> Dictionary:
	if u.moved or u.attacked:
		return {u.pos: 0}
	return grid.reachable(u.pos, db.movement_points(u.unit_id), tm.enemy_tiles_of(u.side), tm.tiles_of(u.side))


func move(u: BattleUnit, dest: Vector2i) -> bool:
	if not can_act(u) or u.moved or u.attacked or dest == u.pos:
		return false
	if not reachable_for(u).has(dest):
		return false
	u.facing = dir_toward(u.pos, dest)
	u.pos = dest
	u.moved = true
	return true


## from에서 to를 향하는 4방향 중 주된 방향
static func dir_toward(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


## 공격자가 대상 차체의 앞쪽 반면에 있으면 정면, 옆이나 뒤에 있으면 측면
static func hit_facing(target_pos: Vector2i, target_facing: Vector2i, attacker_pos: Vector2i) -> String:
	var d := attacker_pos - target_pos
	return "front" if d.x * target_facing.x + d.y * target_facing.y > 0 else "side"


func targets_from(u: BattleUnit, from_pos: Vector2i) -> Array:
	var out: Array = []
	for t in tm.units:
		if t.is_alive() and t.side != u.side:
			var dist := SquareGrid.distance(from_pos, t.pos)
			if dist >= 1 and dist <= Combat.MAX_RANGE_TILES:
				out.append(t)
	return out


func targets_for(u: BattleUnit) -> Array:
	if not can_act(u) or u.attacked:
		return []
	return targets_from(u, u.pos)


## from_pos에서 공격한다고 가정했을 때의 예측. UI 표시와 AI 판단에 같이 쓴다.
func preview_from(u: BattleUnit, from_pos: Vector2i, target: BattleUnit) -> Dictionary:
	var dist := SquareGrid.distance(from_pos, target.pos)
	var facing := hit_facing(target.pos, target.facing, from_pos)
	var p := Combat.preview(db, u.unit_id, u.veterancy, target.unit_id, dist, facing)
	p["facing"] = facing
	if p["can_attack"]:
		p["expected_losses"] = p["kill_per_shot"] * u.strength
	return p


## 공격 후 대상이 살아 있으면 반격한다. 공격한 유닛은 이번 턴에 더 이상 움직일 수 없다.
func attack(u: BattleUnit, target: BattleUnit) -> Dictionary:
	if not targets_for(u).has(target):
		return {}
	var dist := SquareGrid.distance(u.pos, target.pos)
	var facing := hit_facing(target.pos, target.facing, u.pos)
	var losses := Combat.resolve(db, u.unit_id, u.veterancy, u.strength,
			target.unit_id, target.strength, dist, facing, rng)
	target.strength -= losses
	u.facing = dir_toward(u.pos, target.pos)
	var counter := 0
	if target.is_alive():
		var counter_facing := hit_facing(u.pos, u.facing, target.pos)
		counter = Combat.resolve(db, target.unit_id, target.veterancy, target.strength,
				u.unit_id, u.strength, dist, counter_facing, rng)
		u.strength -= counter
	u.attacked = true
	u.moved = true
	return {"losses": losses, "counter": counter, "facing": facing}


func end_turn() -> void:
	tm.end_turn()


func winner() -> String:
	return tm.winner()
