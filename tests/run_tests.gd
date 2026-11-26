extends SceneTree
## 간단한 테스트 실행기. 외부 플러그인 없이 돌아간다.
## 실행: godot --headless --path . -s tests/run_tests.gd

const TEST_FILES := [
	"res://tests/test_unit_db.gd",
	"res://tests/test_grid_map.gd",
	"res://tests/test_combat.gd",
	"res://tests/test_fusion.gd",
	"res://tests/test_turn_manager.gd",
	"res://tests/test_battle.gd",
]

var passed := 0
var failed := 0
var _current := ""


func _initialize() -> void:
	for path in TEST_FILES:
		var script = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			printerr("FAIL %s: script failed to load" % path)
			continue
		var suite = script.new()
		for m in suite.get_method_list():
			if m["name"].begins_with("test_"):
				_current = "%s::%s" % [path.get_file(), m["name"]]
				suite.call(m["name"], self)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, msg: String = "") -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL %s: %s" % [_current, msg])


func near(a: float, b: float, msg: String = "", eps: float = 0.01) -> void:
	check(absf(a - b) <= eps, "%s (got %f, expected %f)" % [msg, a, b])
