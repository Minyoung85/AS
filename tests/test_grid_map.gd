extends RefCounted

const SquareGrid = preload("res://scripts/core/grid_map.gd")


func test_open_field_reach(t) -> void:
	var g := SquareGrid.new(10, 10)
	var r := g.reachable(Vector2i(5, 5), 2, [])
	t.check(r.size() == 13, "diamond of radius 2 = 13 tiles (got %d)" % r.size())
	t.check(r[Vector2i(5, 5)] == 0, "start cost 0")


func test_forest_costs_more(t) -> void:
	var g := SquareGrid.new(5, 1)
	g.set_terrain(Vector2i(1, 0), "forest")
	var r := g.reachable(Vector2i(0, 0), 2, [])
	t.check(r.has(Vector2i(1, 0)), "can enter forest")
	t.check(not r.has(Vector2i(2, 0)), "forest uses all MP")


func test_water_blocks(t) -> void:
	var g := SquareGrid.new(3, 1)
	g.set_terrain(Vector2i(1, 0), "water")
	t.check(not g.reachable(Vector2i(0, 0), 5, []).has(Vector2i(2, 0)), "water blocks")


func test_zoc_stops_movement(t) -> void:
	var g := SquareGrid.new(7, 1)
	var r := g.reachable(Vector2i(0, 0), 6, [Vector2i(4, 0)])
	t.check(r.has(Vector2i(3, 0)), "can enter ZOC tile")
	t.check(not r.has(Vector2i(4, 0)), "cannot enter enemy tile")
	t.check(not r.has(Vector2i(5, 0)), "cannot pass enemy")


func test_zoc_blocks_slipping_past(t) -> void:
	# 적 옆을 지나쳐 뒤로 돌아갈 수 없어야 한다
	var g := SquareGrid.new(5, 3)
	var r := g.reachable(Vector2i(0, 0), 10, [Vector2i(2, 1)])
	t.check(r.has(Vector2i(2, 0)), "enter ZOC")
	t.check(not r.has(Vector2i(3, 0)), "stopped in ZOC (top)")
	t.check(not r.has(Vector2i(4, 1)), "cannot reach behind enemy")


func test_friendly_passable_not_stoppable(t) -> void:
	var g := SquareGrid.new(4, 1)
	var r := g.reachable(Vector2i(0, 0), 3, [], [Vector2i(1, 0)])
	t.check(not r.has(Vector2i(1, 0)), "cannot stop on friend")
	t.check(r.has(Vector2i(2, 0)), "can pass through friend")
