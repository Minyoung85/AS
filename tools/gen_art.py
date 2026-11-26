#!/usr/bin/env python3
"""유닛 아이콘(위에서 본 전차)과 지형 타일 SVG를 생성한다.

    python3 tools/gen_art.py

전차는 실제 치수(m)를 SCALE(px/m)로 환산해서 그린다. 모든 전차는 오른쪽(+x)을 향한다.
게임에서는 차체 방향(facing)에 맞춰 회전시킨다.
"""
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UNIT_DIR = ROOT / "assets" / "units"
TILE_DIR = ROOT / "assets" / "tiles"
SIZE = 64
C = SIZE / 2
SCALE = 6.6  # px per meter
GUN_TIP_MAX = 30.5  # 포구가 타일 밖으로 너무 나가지 않게 차체를 뒤로 민다

NATION = {
    "USA": {"base": "#5d6136", "dark": "#3f4224", "light": "#7a7f4a"},
    "USSR": {"base": "#47602f", "dark": "#2f421f", "light": "#5f7c41"},
    "Germany": {"base": "#c4a76a", "dark": "#8f7745", "light": "#dcc48c"},
}
TRACK = "#2b2b28"
TRACK_LINE = "#4a4a44"
OUTLINE = "#1c1c18"

# 치수 단위: m. hull_l/hull_w = 차체(궤도 포함 전폭), track_w = 궤도 폭
# turret_x = 포탑 중심이 차체 중심에서 앞쪽으로 떨어진 거리
# gun_l = 포신 길이(구경 x 구경장), gun_d = 포신 굵기(표현용)
TANKS = {
    "m4a3_75": dict(nation="USA", hull_l=5.9, hull_w=2.62, track_w=0.42, turret="sherman",
                    turret_l=2.3, turret_w=1.95, turret_x=0.15, gun_l=3.0, gun_d=0.22,
                    muzzle=None, star=True),
    "m4a3e8": dict(nation="USA", hull_l=6.0, hull_w=2.99, track_w=0.58, turret="t23",
                   turret_l=2.75, turret_w=2.05, turret_x=0.2, gun_l=3.96, gun_d=0.22,
                   muzzle="brake", star=True),
    "t34_76_1941": dict(nation="USSR", hull_l=5.92, hull_w=3.0, track_w=0.5, turret="t34_76",
                        turret_l=2.1, turret_w=1.9, turret_x=0.75, gun_l=3.16, gun_d=0.2,
                        muzzle=None, sloped_front=True),
    "t34_85": dict(nation="USSR", hull_l=6.1, hull_w=3.0, track_w=0.5, turret="t34_85",
                   turret_l=2.75, turret_w=2.3, turret_x=0.45, gun_l=4.64, gun_d=0.23,
                   muzzle=None, sloped_front=True),
    "pz4_h": dict(nation="Germany", hull_l=5.89, hull_w=2.88, track_w=0.4, turret="pz4",
                  turret_l=2.3, turret_w=1.75, turret_x=0.1, gun_l=3.6, gun_d=0.2,
                  muzzle="ball", skirts=True),
    "tiger1": dict(nation="Germany", hull_l=6.3, hull_w=3.56, track_w=0.72, turret="tiger",
                   turret_l=2.9, turret_w=2.9, turret_x=0.0, gun_l=4.93, gun_d=0.26,
                   muzzle="double"),
}


def f(v):
    return f"{v:.2f}"


def rect(x, y, w, h, fill, stroke=OUTLINE, sw=0.8, rx=0, extra=""):
    return (f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="{f(rx)}" '
            f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}" {extra}/>')


def poly(pts, fill, stroke=OUTLINE, sw=0.8):
    s = " ".join(f"{f(x)},{f(y)}" for x, y in pts)
    return f'<polygon points="{s}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"/>'


def circle(x, y, r, fill, stroke=OUTLINE, sw=0.8):
    return f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(r)}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'


def ellipse(x, y, rx, ry, fill, stroke=OUTLINE, sw=0.8):
    return f'<ellipse cx="{f(x)}" cy="{f(y)}" rx="{f(rx)}" ry="{f(ry)}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'


def star(x, y, r, fill="#e8e4d4"):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.4
        pts.append((x + rr * math.cos(a), y + rr * math.sin(a)))
    return poly(pts, fill, stroke="none", sw=0)


def tank_svg(spec):
    col = NATION[spec["nation"]]
    L, W = spec["hull_l"] * SCALE, spec["hull_w"] * SCALE
    tw = spec["track_w"] * SCALE
    tx = spec["turret_x"] * SCALE
    tl, twid = spec["turret_l"] * SCALE, spec["turret_w"] * SCALE
    gun_l, gun_d = spec["gun_l"] * SCALE, max(spec["gun_d"] * SCALE, 1.6)

    # 포구 위치를 계산해서 필요하면 전체를 뒤로 민다
    gun_root = tx + tl * 0.45
    tip = gun_root + gun_l
    shift = min(0.0, GUN_TIP_MAX - tip)
    cx = C + shift
    x0, y0 = cx - L / 2, C - W / 2

    out = []
    # 그림자
    out.append(rect(x0 + 1.5, y0 + 2, L, W, "#000000", stroke="none", sw=0, rx=2, extra='opacity="0.25"'))

    # 측면 장갑판(Schürzen)
    if spec.get("skirts"):
        sk = 0.22 * SCALE
        for yy in (y0 - sk, y0 + W):
            n = 5
            seg = (L * 0.86) / n
            for i in range(n):
                out.append(rect(x0 + L * 0.1 + i * seg, yy, seg - 0.5, sk, col["dark"], sw=0.5))

    # 궤도
    for yy in (y0, y0 + W - tw):
        out.append(rect(x0, yy, L, tw, TRACK, rx=1.2))
        step = 1.8
        xx = x0 + 1
        while xx < x0 + L - 1:
            out.append(f'<line x1="{f(xx)}" y1="{f(yy + 0.6)}" x2="{f(xx)}" y2="{f(yy + tw - 0.6)}" '
                       f'stroke="{TRACK_LINE}" stroke-width="0.7"/>')
            xx += step

    # 차체 상부
    hx0, hy0, hw = x0 + 0.6, y0 + tw * 0.55, W - tw * 1.1
    if spec.get("sloped_front"):
        nose = L * 0.16
        out.append(poly([(hx0, hy0), (hx0 + L - 1.2 - nose, hy0), (hx0 + L - 1.2, hy0 + hw * 0.12),
                         (hx0 + L - 1.2, hy0 + hw * 0.88), (hx0 + L - 1.2 - nose, hy0 + hw), (hx0, hy0 + hw)],
                        col["base"]))
        out.append(poly([(hx0 + L - 1.2 - nose, hy0 + 0.6), (hx0 + L - 1.6, hy0 + hw * 0.14),
                         (hx0 + L - 1.6, hy0 + hw * 0.86), (hx0 + L - 1.2 - nose, hy0 + hw - 0.6)],
                        col["light"], stroke="none", sw=0))
    else:
        out.append(rect(hx0, hy0, L - 1.2, hw, col["base"], rx=1.5))
        out.append(rect(hx0 + L * 0.8, hy0 + 0.8, L * 0.17, hw - 1.6, col["light"], stroke="none", sw=0, rx=1))

    # 엔진 덱 그릴
    for i in range(2 if spec.get("star") else 4):
        gx = hx0 + 2 + i * 2.2
        out.append(f'<line x1="{f(gx)}" y1="{f(hy0 + hw * 0.22)}" x2="{f(gx)}" y2="{f(hy0 + hw * 0.78)}" '
                   f'stroke="{col["dark"]}" stroke-width="1"/>')
    if spec.get("star"):
        out.append(star(hx0 + L * 0.2, C, hw * 0.24))

    # 포탑
    tcx = cx + tx
    kind = spec["turret"]
    if kind == "sherman":
        out.append(ellipse(tcx, C, tl / 2, twid / 2, col["base"]))
        out.append(rect(tcx + tl * 0.36, C - twid * 0.28, tl * 0.16, twid * 0.56, col["dark"], rx=1))
        out.append(circle(tcx - tl * 0.12, C + twid * 0.2, twid * 0.15, col["light"]))
    elif kind == "t23":
        out.append(rect(tcx - tl * 0.55, C - twid * 0.36, tl * 0.25, twid * 0.72, col["base"], rx=2))
        out.append(ellipse(tcx + tl * 0.05, C, tl * 0.42, twid / 2, col["base"]))
        out.append(rect(tcx + tl * 0.38, C - twid * 0.3, tl * 0.12, twid * 0.6, col["dark"], rx=1))
        out.append(circle(tcx - tl * 0.1, C + twid * 0.22, twid * 0.14, col["light"]))
        out.append(circle(tcx - tl * 0.1, C - twid * 0.22, twid * 0.11, col["light"]))
    elif kind == "t34_76":
        out.append(poly([(tcx - tl / 2, C - twid / 2), (tcx + tl * 0.3, C - twid * 0.36),
                         (tcx + tl / 2, C - twid * 0.18), (tcx + tl / 2, C + twid * 0.18),
                         (tcx + tl * 0.3, C + twid * 0.36), (tcx - tl / 2, C + twid / 2)], col["base"]))
        out.append(rect(tcx - tl * 0.3, C - twid * 0.3, tl * 0.4, twid * 0.6, col["light"], sw=0.6, rx=2))
    elif kind == "t34_85":
        out.append(rect(tcx - tl / 2, C - twid / 2, tl, twid, col["base"], rx=twid * 0.32))
        out.append(rect(tcx + tl * 0.38, C - twid * 0.22, tl * 0.14, twid * 0.44, col["dark"], rx=1))
        out.append(circle(tcx - tl * 0.22, C + twid * 0.22, twid * 0.15, col["light"]))
        out.append(rect(tcx - tl * 0.3, C - twid * 0.34, tl * 0.22, twid * 0.2, col["light"], sw=0.6, rx=1))
    elif kind == "pz4":
        # 포탑 측면 장갑판으로 둘러싼 육각형 포탑
        out.append(rect(tcx - tl * 0.6, C - twid * 0.68, tl * 1.0, twid * 1.36, col["dark"], rx=3))
        out.append(poly([(tcx - tl / 2, C - twid * 0.42), (tcx + tl * 0.28, C - twid / 2),
                         (tcx + tl / 2, C - twid * 0.2), (tcx + tl / 2, C + twid * 0.2),
                         (tcx + tl * 0.28, C + twid / 2), (tcx - tl / 2, C + twid * 0.42)], col["base"]))
        out.append(circle(tcx - tl * 0.3, C, twid * 0.2, col["light"]))
    elif kind == "tiger":
        out.append(ellipse(tcx - tl * 0.05, C, tl * 0.48, twid / 2, col["base"]))
        out.append(rect(tcx + tl * 0.3, C - twid * 0.36, tl * 0.2, twid * 0.72, col["dark"], rx=1.5))
        out.append(circle(tcx - tl * 0.25, C + twid * 0.26, twid * 0.13, col["light"]))
        out.append(rect(tcx - tl * 0.38, C - twid * 0.34, tl * 0.2, twid * 0.18, col["light"], sw=0.6, rx=1))

    # 포신
    out.append(rect(cx + gun_root, C - gun_d / 2, gun_l, gun_d, col["dark"], sw=0.7))
    mx = cx + gun_root + gun_l
    if spec.get("muzzle") == "brake":
        out.append(rect(mx - 2.2, C - gun_d * 0.85, 2.6, gun_d * 1.7, col["dark"], sw=0.6))
    elif spec.get("muzzle") == "ball":
        out.append(rect(mx - 2.0, C - gun_d * 0.95, 2.4, gun_d * 1.9, col["dark"], sw=0.6, rx=1))
    elif spec.get("muzzle") == "double":
        out.append(rect(mx - 3.2, C - gun_d * 0.95, 3.6, gun_d * 1.9, col["dark"], sw=0.6))
        out.append(f'<line x1="{f(mx - 1.4)}" y1="{f(C - gun_d * 0.95)}" x2="{f(mx - 1.4)}" '
                   f'y2="{f(C + gun_d * 0.95)}" stroke="{OUTLINE}" stroke-width="0.6"/>')

    body = "\n  ".join(out)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" '
            f'viewBox="0 0 {SIZE} {SIZE}">\n  {body}\n</svg>\n')


# ------------------------------------------------------------------ 지형 타일

GRASS = "#8bab66"


def svg_wrap(body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" '
            f'viewBox="0 0 {SIZE} {SIZE}">\n  ' + "\n  ".join(body) + "\n</svg>\n")


def tufts(rng, n, color, opacity=0.55):
    out = []
    for _ in range(n):
        x, y = rng.uniform(4, 60), rng.uniform(4, 60)
        for dx in (-1.5, 0, 1.5):
            out.append(f'<line x1="{f(x + dx)}" y1="{f(y)}" x2="{f(x + dx * 1.6)}" y2="{f(y - 3)}" '
                       f'stroke="{color}" stroke-width="0.9" stroke-linecap="round" opacity="{opacity}"/>')
    return out


def plain(seed):
    rng = random.Random(seed)
    body = [f'<rect width="64" height="64" fill="{GRASS}"/>']
    for _ in range(5):
        body.append(ellipse(rng.uniform(16, 48), rng.uniform(14, 50), rng.uniform(6, 12), rng.uniform(4, 8),
                            "#9bbb74", stroke="none", sw=0).replace("/>", ' opacity="0.5"/>'))
    body += tufts(rng, 7, "#6d8c4c")
    return svg_wrap(body)


def forest(seed):
    rng = random.Random(seed)
    body = [f'<rect width="64" height="64" fill="#6f8f4f"/>']
    trees = []
    for gx in range(3):
        for gy in range(3):
            trees.append((10 + gx * 22 + rng.uniform(-5, 5), 10 + gy * 22 + rng.uniform(-5, 5), rng.uniform(8, 11)))
    trees.sort(key=lambda t: t[1])
    for x, y, r in trees:
        body.append(circle(x + 2, y + 3, r, "#000000", stroke="none", sw=0).replace("/>", ' opacity="0.25"/>'))
    for x, y, r in trees:
        body.append(circle(x, y, r, "#3e6a2c", stroke="#2c4d1f", sw=0.8))
        body.append(circle(x - r * 0.25, y - r * 0.3, r * 0.55, "#4f8138", stroke="none", sw=0))
        body.append(circle(x - r * 0.35, y - r * 0.4, r * 0.22, "#68a04a", stroke="none", sw=0))
    return svg_wrap(body)


def hill(seed):
    rng = random.Random(seed)
    cx, cy = 30 + rng.uniform(-2, 2), 30 + rng.uniform(-2, 2)
    body = ['<defs><radialGradient id="h" cx="0.42" cy="0.38" r="0.62">'
            '<stop offset="0" stop-color="#d6c99b"/><stop offset="0.55" stop-color="#b8a674"/>'
            '<stop offset="1" stop-color="#9a8e5c" stop-opacity="0"/></radialGradient>'
            '<radialGradient id="s" cx="0.5" cy="0.5" r="0.5">'
            '<stop offset="0.6" stop-color="#3d3a22" stop-opacity="0.35"/>'
            '<stop offset="1" stop-color="#3d3a22" stop-opacity="0"/></radialGradient></defs>',
            f'<rect width="64" height="64" fill="{GRASS}"/>']
    body.append(ellipse(cx + 5, cy + 6, 27, 23, "url(#s)", stroke="none", sw=0))
    body.append(ellipse(cx, cy, 31, 27, "url(#h)", stroke="none", sw=0))
    for i, (rx, ry) in enumerate([(19, 15), (11, 8.5)]):
        body.append(f'<ellipse cx="{f(cx - i)}" cy="{f(cy - i)}" rx="{rx}" ry="{ry}" fill="none" '
                    f'stroke="#8a7a4c" stroke-width="0.8" stroke-dasharray="5 3" opacity="0.55"/>')
    body += tufts(rng, 3, "#6d8c4c", 0.5)
    return svg_wrap(body)


def water(seed):
    rng = random.Random(seed)
    body = ['<defs><linearGradient id="w" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="#4f86b8"/><stop offset="1" stop-color="#3f73a3"/></linearGradient></defs>',
            '<rect width="64" height="64" fill="url(#w)"/>']
    for _ in range(5):
        x, y = rng.uniform(6, 50), rng.uniform(8, 58)
        body.append(f'<path d="M{f(x)},{f(y)} q3,-3 6,0 q3,3 6,0" fill="none" stroke="#8fbbe0" '
                    f'stroke-width="1.2" stroke-linecap="round" opacity="0.8"/>')
    return svg_wrap(body)


def city(seed):
    rng = random.Random(seed)
    body = ['<rect width="64" height="64" fill="#9a968a"/>']
    blocks = [(4, 4, 24, 18), (34, 6, 24, 16), (6, 30, 18, 26), (30, 32, 28, 22)]
    for x, y, w, h in blocks:
        x += rng.uniform(-1, 1)
        y += rng.uniform(-1, 1)
        roof = rng.choice(["#a5503a", "#8e4434", "#6f6a62", "#b06a48"])
        body.append(rect(x + 2, y + 2.5, w, h, "#000000", stroke="none", sw=0).replace("/>", ' opacity="0.3"/>'))
        body.append(rect(x, y, w, h, roof, stroke="#3b2a22", sw=0.8))
        if w >= h:
            body.append(f'<line x1="{f(x + 1)}" y1="{f(y + h / 2)}" x2="{f(x + w - 1)}" y2="{f(y + h / 2)}" '
                        f'stroke="#3b2a22" stroke-width="0.8" opacity="0.7"/>')
        else:
            body.append(f'<line x1="{f(x + w / 2)}" y1="{f(y + 1)}" x2="{f(x + w / 2)}" y2="{f(y + h - 1)}" '
                        f'stroke="#3b2a22" stroke-width="0.8" opacity="0.7"/>')
    return svg_wrap(body)


TILES = {
    "plain": (plain, 3),
    "forest": (forest, 3),
    "hill": (hill, 2),
    "water": (water, 2),
    "city": (city, 2),
}


def main():
    UNIT_DIR.mkdir(parents=True, exist_ok=True)
    TILE_DIR.mkdir(parents=True, exist_ok=True)
    for uid, spec in TANKS.items():
        (UNIT_DIR / f"{uid}.svg").write_text(tank_svg(spec))
    for name, (fn, variants) in TILES.items():
        for v in range(variants):
            (TILE_DIR / f"{name}_{v}.svg").write_text(fn(1000 + v * 17 + len(name)))
    print(f"units: {len(TANKS)}, tiles: {sum(v for _, v in TILES.values())}")


if __name__ == "__main__":
    main()
