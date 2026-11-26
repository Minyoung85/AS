extends RefCounted
## 카드 합성 규칙. 현실감을 지키기 위해 두 가지 경로만 허용한다.
##
## 1. 합류(merge): 같은 기종 카드 2장 → 숙련도 +1 (승무원 경험 통합)
##    병기 성능은 그대로이고 명중률 같은 승무원 능력만 오른다.
## 2. 개량(upgrade): 숙련도 조건을 채우면 역사적 후속형으로 진화
##    예) T-34/76 → T-34-85, M4A3(75) → M4A3E8(76)
##    새 장비 적응을 위해 숙련도가 UPGRADE_VET_COST만큼 내려간다.

const Card = preload("res://scripts/cards/card.gd")
const UnitDB = preload("res://scripts/core/unit_db.gd")

const UPGRADE_VET_COST := 2
const DEFAULT_UPGRADE_MIN_VET := 3


static func can_merge(a: Card, b: Card) -> bool:
	return a != b and a.unit_id == b.unit_id and a.veterancy < Card.MAX_VET


## 두 재료 카드는 호출한 쪽에서 컬렉션에서 제거한다.
static func merge(a: Card, b: Card, new_uid: int) -> Card:
	assert(can_merge(a, b))
	var vet := mini(maxi(a.veterancy, b.veterancy) + 1, Card.MAX_VET)
	return Card.new(new_uid, a.unit_id, vet)


static func upgrade_target(db: UnitDB, card: Card) -> String:
	return db.get_raw(card.unit_id).get("upgrades_to", "")


static func can_upgrade(db: UnitDB, card: Card) -> bool:
	var target := upgrade_target(db, card)
	if target == "" or not db.has_unit(target):
		return false
	var min_vet := int(db.get_raw(card.unit_id).get("upgrade_min_vet", DEFAULT_UPGRADE_MIN_VET))
	return card.veterancy >= min_vet


static func upgrade(db: UnitDB, card: Card, new_uid: int) -> Card:
	assert(can_upgrade(db, card))
	return Card.new(new_uid, upgrade_target(db, card), card.veterancy - UPGRADE_VET_COST)
