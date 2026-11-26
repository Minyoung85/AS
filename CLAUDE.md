# Grid Strategy

A 2D, turn-based, square-grid military strategy game for mobile (Android/iOS), built in Godot 4.4 with GDScript.
It uses real weapon data, and players build their own army through card fusion. Monetization is ads (AdMob).
For design details, see `docs/DESIGN.md`.

## Rules
- Use **Godot 4.x syntax only**. Do not use Godot 3 syntax such as `yield`, `export var`, `onready var`, `instance()`, or `KinematicBody2D`.
- Do not use these names for scripts or constants, because they clash with Godot built-in classes: `GridMap`, `Card`, `Timer`, `Tween`, and so on (`Card` is safe only as a preload const).
- Game rules live in `scripts/core/` and `scripts/cards/` as RefCounted scripts that do not depend on Nodes. UI and scenes only call these scripts. Battle rules: `scripts/core/battle.gd`; enemy AI: `scripts/core/ai.gd`; battle screen (drawing and input only): `scenes/battle_screen.gd`.
- Reference other scripts with `const X = preload("res://...")` instead of `class_name` (this keeps headless tests running without an import step).
- Inject randomness from outside as a `RandomNumberGenerator`, for reproducible tests and replays.

## Weapon data
- `data/units.json` stores **real-world specs only**. Derive game values (movement points, kill chance, and so on) with the formulas in `scripts/core/unit_db.gd`.
- For balance changes, adjust formula coefficients, not real-world values.
- Fill in `source` when adding or changing data. Leave `verified` as `false` until the value has been checked against a source.

## Tests
```bash
godot --headless --path . -s res://tests/run_tests.gd
```
When you add a test file, register it in `TEST_FILES` in `tests/run_tests.gd`. A test function looks like `func test_xxx(t)`, and checks use `t.check(cond, msg)` or `t.near(a, b, msg)`.

## Checking the screen
Under a virtual display (Xvfb), run with `--rendering-method gl_compatibility` and save screenshots with `root.get_texture().get_image().save_png()`.
