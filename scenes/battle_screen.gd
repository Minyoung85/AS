extends Node2D
## 전투 화면. 규칙은 scripts/core/battle.gd에 있고, 이 파일은 그리기와 입력만 담당한다.
##
## 조작 (터치/마우스 공통):
##  - 아군 유닛 탭 → 선택. 파란 칸 = 이동 가능, 빨간 테두리 = 공격 가능
##  - 파란 칸 탭 → 이동
##  - 빨간 테두리 적 탭 → 공격 예측 표시, 같은 적을 한 번 더 탭 → 공격
##  - 턴 종료 버튼 → 적 턴 진행

const UnitDB = preload("res://scripts/core/unit_db.gd")
const Battle = preload("res://scripts/core/battle.gd")
const AI = preload("res://scripts/core/ai.gd")
## 웹에서는 시스템 글꼴을 쓸 수 없으므로 한글 글꼴을 직접 포함한다 (Pretendard, OFL)
const UI_FONT = preload("res://assets/fonts/Pretendard-Regular.subset.woff2")

const SCENARIO_PATH := "res://data/scenarios/demo.json"
const PLAYER_SIDE := "blue"
const TILE := 64
const ORIGIN := Vector2(24, 76)
const PANEL_X := 944.0
const PANEL_W := 312.0
const AI_STEP_SEC := 0.5

const SIDE_NAMES := {"blue": "아군", "red": "적군"}
const SIDE_COLORS := {"blue": Color("2f5fb3"), "red": Color("b33a2f")}
const FACING_NAMES := {"front": "정면", "side": "측면"}
const TERRAIN_NAMES := {
	"plain": "평지", "road": "도로", "city": "도시",
	"forest": "숲", "hill": "언덕", "water": "강",
}
const TERRAIN_COLORS := {
	"plain": Color("8fae6b"), "road": Color("c9b48a"), "city": Color("9c9c9c"),
	"forest": Color("4f7a3a"), "hill": Color("a8905e"), "water": Color("4a7fb0"),
}

var db: UnitDB
var battle: Battle
var selected = null
var reach: Dictionary = {}
var targets: Array = []
var pending_target = null
var busy := false

var _turn_label: Label
var _info_label: Label
var _log_label: Label
var _end_button: Button


func _ready() -> void:
	db = UnitDB.new()
	db.load_json("res://data/units.json")
	var f := FileAccess.open(SCENARIO_PATH, FileAccess.READ)
	var scenario: Dictionary = JSON.parse_string(f.get_as_text())
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	battle = Battle.from_scenario(db, scenario, rng)
	_build_ui()
	_show_text("유닛을 탭해서 선택하세요.")
	_refresh()


# ---------------------------------------------------------------- UI 구성

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_turn_label = Label.new()
	_turn_label.position = Vector2(24, 16)
	_turn_label.add_theme_font_size_override("font_size", 30)
	layer.add_child(_turn_label)

	var panel := PanelContainer.new()
	panel.position = Vector2(PANEL_X, ORIGIN.y)
	panel.custom_minimum_size = Vector2(PANEL_W, 440)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for m in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(m, 16)
	panel.add_child(margin)
	_info_label = Label.new()
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info_label.custom_minimum_size = Vector2(PANEL_W - 32, 0)
	_info_label.add_theme_font_size_override("font_size", 20)
	margin.add_child(_info_label)

	_end_button = Button.new()
	_end_button.text = "턴 종료"
	_end_button.position = Vector2(PANEL_X, 540)
	_end_button.custom_minimum_size = Vector2(PANEL_W, 112)
	_end_button.add_theme_font_size_override("font_size", 32)
	_end_button.pressed.connect(_on_end_turn)
	layer.add_child(_end_button)

	_log_label = Label.new()
	_log_label.position = Vector2(24, 664)
	_log_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_log_label)


func _refresh() -> void:
	var w := battle.winner()
	if w != "":
		_turn_label.text = "승리!" if w == PLAYER_SIDE else "패배..."
	else:
		_turn_label.text = "턴 %d · %s 차례" % [battle.tm.turn, SIDE_NAMES[battle.tm.current_side()]]
	_end_button.disabled = busy or w != "" or battle.tm.current_side() != PLAYER_SIDE
	queue_redraw()


func _show_text(text: String) -> void:
	_info_label.text = text


func _log(text: String) -> void:
	_log_label.text = text


func _name(u) -> String:
	return "%s %s" % [SIDE_NAMES[u.side], db.get_raw(u.unit_id)["name"]]


# ---------------------------------------------------------------- 입력

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = make_input_local(event).position
		var cell := Vector2i(((local - ORIGIN) / TILE).floor())
		if battle.grid.in_bounds(cell):
			_on_tap(cell)


func _on_tap(cell: Vector2i) -> void:
	if busy or battle.winner() != "" or battle.tm.current_side() != PLAYER_SIDE:
		return
	var u = battle.unit_at(cell)

	if selected != null:
		if u != null and targets.has(u):
			if pending_target == u:
				_do_attack(selected, u)
			else:
				pending_target = u
				_show_preview(selected, u)
				queue_redraw()
			return
		if u == null and reach.has(cell) and battle.move(selected, cell):
			_log("%s 이동" % _name(selected))
			_select(selected)
			return

	if u != null and u.side == PLAYER_SIDE:
		_select(u)
	elif u != null:
		_deselect()
		_show_unit_info(u)
	else:
		_deselect()
		_show_tile_info(cell)


func _select(u) -> void:
	selected = u
	reach = battle.reachable_for(u)
	reach.erase(u.pos)
	targets = battle.targets_for(u)
	pending_target = null
	_show_unit_info(u)
	queue_redraw()


func _deselect() -> void:
	selected = null
	reach = {}
	targets = []
	pending_target = null
	queue_redraw()


func _do_attack(attacker, target) -> void:
	var r: Dictionary = battle.attack(attacker, target)
	_log("%s → %s (%s): %d대 격파 / 반격으로 %d대 손실" % [
		_name(attacker), _name(target), FACING_NAMES[r["facing"]], r["losses"], r["counter"]])
	_deselect()
	_show_unit_info(attacker)
	_refresh()


func _on_end_turn() -> void:
	if busy or battle.tm.current_side() != PLAYER_SIDE or battle.winner() != "":
		return
	busy = true
	_deselect()
	battle.end_turn()
	_refresh()
	_show_text("적군 행동 중...")
	var report: Array = ["적군 행동"]
	for u in battle.tm.units_of(battle.tm.current_side()):
		var r: Dictionary = AI.act_unit(battle, u)
		var short: String = db.get_raw(u.unit_id)["short"]
		if r.has("attack"):
			var a: Dictionary = r["attack"]
			_log("%s → %s (%s): %d대 격파 / 반격으로 %d대 손실" % [
				_name(u), _name(r["target"]), FACING_NAMES[a["facing"]], a["losses"], a["counter"]])
			report.append("· %s → %s: %d대 격파, %d대 손실" % [
				short, db.get_raw(r["target"].unit_id)["short"], a["losses"], a["counter"]])
		elif r.has("moved_to"):
			_log("%s 이동" % _name(u))
			report.append("· %s 이동" % short)
		_show_text("\n".join(report))
		queue_redraw()
		await get_tree().create_timer(AI_STEP_SEC).timeout
		if battle.winner() != "":
			break
	if battle.winner() == "":
		battle.end_turn()
	busy = false
	_refresh()


# ---------------------------------------------------------------- 정보 패널

func _show_unit_info(u) -> void:
	var raw: Dictionary = db.get_raw(u.unit_id)
	var state := "대기"
	if u.attacked:
		state = "행동 완료"
	elif u.moved:
		state = "이동 완료"
	var pen: Dictionary = raw["gun"]["pen_mm"]
	_show_text("\n".join([
		"%s" % raw["name"],
		"%s · 전력 %d/10 · 숙련도 %d" % [SIDE_NAMES[u.side], u.strength, u.veterancy],
		"이동력 %d · %s" % [db.movement_points(u.unit_id), state],
		"",
		"정면 장갑 %d mm (유효 %d)" % [raw["armor"]["front"]["mm"], roundi(db.effective_armor_mm(u.unit_id, "front"))],
		"측면 장갑 %d mm (유효 %d)" % [raw["armor"]["side"]["mm"], roundi(db.effective_armor_mm(u.unit_id, "side"))],
		"주포 %s" % raw["gun"]["name"],
		"관통력 500m %d / 1000m %d mm" % [pen["500"], pen["1000"]],
		"",
		"지형: %s" % TERRAIN_NAMES[battle.grid.get_terrain(u.pos)],
	]))


func _show_preview(attacker, target) -> void:
	var p: Dictionary = battle.preview_from(attacker, attacker.pos, target)
	_show_text("\n".join([
		"공격 예측",
		"",
		"대상: %s" % db.get_raw(target.unit_id)["name"],
		"피격면: %s · 거리 %d m" % [FACING_NAMES[p["facing"]], p["range_m"]],
		"관통력 %d mm vs 장갑 %d mm" % [roundi(p["pen_mm"]), roundi(p["armor_mm"])],
		"명중률 %d%% · 발당 격파율 %d%%" % [roundi(p["hit"] * 100), roundi(p["kill_per_shot"] * 100)],
		"예상 격파 %.1f대" % p["expected_losses"],
		"",
		"같은 적을 한 번 더 탭하면 공격",
	]))


func _show_tile_info(cell: Vector2i) -> void:
	var terrain := battle.grid.get_terrain(cell)
	var cost := battle.grid.move_cost(cell)
	_show_text("%s\n이동 비용 %s" % [TERRAIN_NAMES[terrain], "진입 불가" if cost < 0 else str(cost)])


# ---------------------------------------------------------------- 그리기

func _rect(p: Vector2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(p * TILE), Vector2(TILE, TILE))


func _draw() -> void:
	var g = battle.grid
	for y in g.height:
		for x in g.width:
			var p := Vector2i(x, y)
			_draw_terrain(p, g.get_terrain(p))
	for c in reach:
		draw_rect(_rect(c), Color(0.35, 0.65, 1.0, 0.45))
	for t in targets:
		draw_rect(_rect(t.pos).grow(-2), Color(1.0, 0.2, 0.2), false, 4.0)
	for u in battle.tm.units:
		if u.is_alive():
			_draw_unit(u)
	if selected != null:
		draw_rect(_rect(selected.pos).grow(-1), Color(1.0, 0.9, 0.2), false, 4.0)
	if pending_target != null:
		draw_rect(_rect(pending_target.pos).grow(-1), Color(1.0, 0.9, 0.2), false, 5.0)


func _draw_terrain(p: Vector2i, terrain: String) -> void:
	var r := _rect(p)
	draw_rect(r, TERRAIN_COLORS[terrain])
	var c := r.get_center()
	match terrain:
		"forest":
			for o in [Vector2(-14, 8), Vector2(12, 10), Vector2(0, -12)]:
				draw_circle(c + o, 10.0, Color("355a26"))
		"hill":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-22, 16), c + Vector2(0, -16), c + Vector2(22, 16)]), Color("8a7448"))
		"city":
			for o in [Vector2(-16, -10), Vector2(4, -16), Vector2(-6, 8)]:
				draw_rect(Rect2(c + o, Vector2(14, 14)), Color("6e6e6e"))
		"water":
			for dy in [-10, 8]:
				draw_line(c + Vector2(-20, dy), c + Vector2(20, dy), Color("7aa7d0"), 2.0)
	draw_rect(r, Color(0, 0, 0, 0.18), false, 1.0)


func _draw_unit(u) -> void:
	var r := _rect(u.pos).grow(-7)
	var col: Color = SIDE_COLORS[u.side]
	if u.side == battle.tm.current_side() and u.attacked:
		col = col.darkened(0.45)
	draw_rect(r, col)
	draw_rect(r, Color.BLACK, false, 2.0)

	# 차체 방향 표시
	var c := r.get_center()
	var f := Vector2(u.facing)
	var half := r.size.x / 2.0
	var tip := c + f * (half + 5.0)
	var base := c + f * (half - 5.0)
	var side := Vector2(-f.y, f.x) * 7.0
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color.WHITE)

	var font: Font = UI_FONT
	var short: String = db.get_raw(u.unit_id).get("short", u.unit_id)
	draw_string(font, r.position + Vector2(2, 14), short, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 4, 11, Color.WHITE)
	draw_string(font, r.position + Vector2(3, r.size.y - 4), str(u.strength), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 22, Color.WHITE)
	for i in u.veterancy:
		draw_circle(r.position + Vector2(7 + i * 8, r.size.y - 10), 3.0, Color.GOLD)
