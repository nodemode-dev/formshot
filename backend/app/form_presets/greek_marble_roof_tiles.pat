# Greek marble roof tiles, 2.4 m across: broad flat pans with raised rims and pitched cover tiles in rows, Corinthian manner, honey-stained white marble
grime = 0.4        # lichen and rain marks
worn = 0.35        # chipped edges
@pixel(units=6, out="h1 id cov")
def lay(x, y):
    x, y = (x + 0) % 6, (y + 1) % 6
    i = floor(x / 2)
    a = x - 2 * i - 1
    v = y / 3 + 0.02 * rnd(i, 2, 3)
    j = floor(v)
    f = v - j
    n = 0.03 * worn * fbm(x, y, 0.4, 0.4, 5)
    c = 1 - abs(a)
    if c < 0.30 + n:
        ii = floor((x + 1) / 2) % 3
        w1 = y / 3 + 0.5
        g = w1 - floor(w1)
        e = smoothstep(min(g, 1 - g), 0.002, 0.008)
        return 0.50 + 0.42 * (1 - c / 0.30) * 1 + 0.07 * g - 0.05 * (1 - e), 1 + ii + 3 * (floor(w1) % 2), 1
    rim = smoothstep(c, 0.42, 0.36) * 0.16
    return 0.18 + rim + 0.20 * f + 0.02 * smoothstep(f, 0.95, 0.99), 20 + i + 3 * (j % 2), 0
w    = lay()
own  = tile_random(w.id, seed=1431).value
d    = fine_detail(id=w.id, size=0.05, specks=0.45, pits=0.35, seed=1432)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1433)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#cfc6b2"), (0.25, "#dbd3c1"), (0.5, "#c3b699"), (0.75, "#d6cab0"), (1, "#e2dccd")]) * (0.5 + d.tone)
lich = colonies(size=0.022, amount=0.55 * 0.22, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1435)
wall = mix(wall, mix("#8b8672", "#b5b098", lich.interior), 0.85 * lich.mask)
vein = warp(fbm(freq=5, octaves=5, gain=0.55, mode="ridged", seed=1437), amount=0.06, freq=4, seed=1438).smoothstep(0.7, 0.85)
wall = mix(wall, "#a5a39f", 0.35 * vein)
age  = weather(w.h1, id=w.id, amount=grime, scale=0.012, run_length=0.2, seed=1439)
wall = mix(wall, wall * mix("#ffffff", "#7f7460", 0.8), max(0.7 * age.grime, age.runs))
material(relief=0.06, tile_size=2.4, base=surface(albedo=wall, roughness=0.72 + 0.15 * soft, height=w.h1 + 0.012 * d.height))
