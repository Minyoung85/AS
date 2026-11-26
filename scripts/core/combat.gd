extends RefCounted
## 전투 판정. 관통력 대 유효장갑 비율로 격파 확률을 계산한다.
## 유닛 1개 = 차량 여러 대(strength). 차량 한 대가 한 발씩 쏜다.

const UnitDB = preload("res://scripts/core/unit_db.gd")

## 1칸 = 500m
const TILE_METERS := 500.0
const MAX_RANGE_TILES := 2
## 거리(칸)별 기본 명중률
const BASE_HIT := {1: 0.75, 2: 0.5}
## 숙련도 1단계당 명중률 보너스
const VET_HIT_BONUS := 0.04


## 관통력/장갑 비율이 0.8 이하면 0, 1.2 이상이면 1, 그 사이는 선형
static func kill_chance(pen_mm: float, armor_mm: float) -> float:
	return clampf((pen_mm / armor_mm - 0.8) / 0.4, 0.0, 1.0)


## UI의 공격 예측 표시에도 그대로 쓴다.
static func preview(db: UnitDB, attacker_id: String, attacker_vet: int, target_id: String,
		distance_tiles: int, facing: String) -> Dictionary:
	if distance_tiles < 1 or distance_tiles > MAX_RANGE_TILES:
		return {"can_attack": false}
	var range_m := distance_tiles * TILE_METERS
	var pen := db.penetration_mm(attacker_id, range_m)
	var armor := db.effective_armor_mm(target_id, facing)
	var hit := clampf(BASE_HIT[distance_tiles] + VET_HIT_BONUS * attacker_vet, 0.05, 0.95)
	return {
		"can_attack": true,
		"range_m": range_m,
		"pen_mm": pen,
		"armor_mm": armor,
		"hit": hit,
		"kill_per_shot": hit * kill_chance(pen, armor),
	}


## 대상에게 입힌 손실(격파 대수)을 반환한다. 테스트와 리플레이를 위해 rng를 외부에서 주입받는다.
static func resolve(db: UnitDB, attacker_id: String, attacker_vet: int, attacker_strength: int,
		target_id: String, target_strength: int, distance_tiles: int, facing: String,
		rng: RandomNumberGenerator) -> int:
	var p := preview(db, attacker_id, attacker_vet, target_id, distance_tiles, facing)
	if not p["can_attack"]:
		return 0
	var losses := 0
	for i in attacker_strength:
		if rng.randf() < p["kill_per_shot"]:
			losses += 1
	return mini(losses, target_strength)
