extends RefCounted
## 실제 병기 제원(raw data)을 불러오고, 공식으로 게임 수치를 도출한다.
## 규칙: JSON에는 "현실 수치"만 저장하고, 게임 수치는 항상 이 파일의 공식으로 계산한다.
## 밸런스 조정은 데이터를 고치지 말고 공식/계수를 고친다.

## 도로속도(km/h)를 이동력으로 바꾸는 계수. 54km/h → 7, 42km/h → 5
const MP_DIVISOR_KMH := 8.0

var _units: Dictionary = {}


func load_json(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("units"):
		return ERR_PARSE_ERROR
	for u in parsed["units"]:
		_units[u["id"]] = u
	return OK


func has_unit(id: String) -> bool:
	return _units.has(id)


func get_raw(id: String) -> Dictionary:
	return _units[id]


func unit_ids() -> Array:
	return _units.keys()


func movement_points(id: String) -> int:
	return maxi(1, roundi(float(_units[id]["speed_road_kmh"]) / MP_DIVISOR_KMH))


## facing: "front" 또는 "side". 경사장갑 효과 = 두께 / cos(경사각)
func effective_armor_mm(id: String, facing: String) -> float:
	var plate: Dictionary = _units[id]["armor"][facing]
	return float(plate["mm"]) / cos(deg_to_rad(float(plate["slope_deg"])))


## 거리별 관통력 표를 선형 보간한다. 표 범위를 벗어나면 가장 가까운 끝값을 쓴다.
func penetration_mm(id: String, range_m: float) -> float:
	var table: Dictionary = _units[id]["gun"]["pen_mm"]
	var pts: Array = []
	for k in table.keys():
		pts.append(Vector2(float(k), float(table[k])))
	pts.sort_custom(func(a, b): return a.x < b.x)
	if range_m <= pts[0].x:
		return pts[0].y
	for i in range(1, pts.size()):
		if range_m <= pts[i].x:
			var t: float = (range_m - pts[i - 1].x) / (pts[i].x - pts[i - 1].x)
			return lerpf(pts[i - 1].y, pts[i].y, t)
	return pts[-1].y
