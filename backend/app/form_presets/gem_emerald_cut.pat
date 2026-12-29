# Emerald-cut gems, 4 cm across: rows of oblong green gems with cut corners and long mirror steps like a hall of doors, channel set in gold

garden = 0.5       # clouds and flaws in the stones
@pixel(units=6, out="high id step who2")
def cut_(x, y):
    row = floor(y / 1.5)
    r = (row + 4) % 4
    s = x + 0.5 * (r % 2)
    i = floor(s)
    px, py = s - i - 0.5, y - 1.5 * row - 0.75
    ax, ay = abs(px), abs(py)
    e = min(min(0.46 - ax, 0.64 - ay), (0.92 - ax - ay) * 0.7071)
    if ay > 0.69:
        return 0.75 + 0.25 * sqrt(max(1 - ((0.75 - ay) / 0.06) ** 2, 0)), 0, 0, 0
    if e < 0:
        return 0.3, 0, 0, 0
    sd = 0 if (0.46 - ax < 0.64 - ay and 0.46 - ax < (0.92 - ax - ay) * 0.7071) else (1 if 0.64 - ay < (0.92 - ax - ay) * 0.7071 else 2)
    q = 1 if (px if sd == 0 else (py if sd == 1 else px * py)) > 0 else 0
    if sd == 2:
        q = q + 2 * (py > 0)
    k = min(floor(e / 0.075), 3)
    h = 0.35 + (min(e, 0.075) * 3.2 + max(min(e - 0.075, 0.075), 0) * 2 + max(min(e - 0.15, 0.075), 0) * 1.1)
    if k == 3:
        k = 3 + min(floor((e - 0.225) / 0.045), 4)
        if k > 5:
            sd = 1 if py > 0 else 0
    return h, 1 + (i + 6) % 6 + 6 * r, k, 1 + sd * 4 + q + 16 * k
c = cut_()
own = tile_random(c.id, seed=3681).value
@pixel(units=6, out="v")
def lit_(x, y, who, f):
    return rnd(f, who, 3682)
f = lit_(c.id, c.who2)
d = fine_detail(size=0.03, specks=0.15, pits=0.01, seed=3683)
jardin = warp(fbm(freq=9, octaves=7, gain=0.62, mode="ridged", seed=3684), amount=0.03, freq=8, seed=3685)
gem = (c.id > 0) * 1.0
tone = 0.75 * f + 0.2 * own + 0.06 * c.step - 0.1
green = ramp(tone, [(0, "#0f4a35"), (0.25, "#14704c"), (0.5, "#239a68"), (0.75, "#6fcfa0"), (1, "#d2f0dc")])
green = mix(green, "#bfe6cc", garden * 0.6 * jardin.smoothstep(0.72, 0.98))
gold_ = mix("#d1a350", "#efd28e", d.tint)
stone = mix(gold_, green, gem) * (0.92 + 0.16 * d.tone)
material(relief=0.05, tile_size=0.04, base=surface(albedo=stone, roughness=mix(0.2 + 0.08 * d.tone, 0.05, gem), height=c.high, metallic=1 - gem))
