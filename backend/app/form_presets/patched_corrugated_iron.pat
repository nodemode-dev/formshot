# Patched corrugated iron, 2.4 m across: shanty roof nailed together from old sheets, rust red, zinc grey and flaking blue, laps, nails and different waves
rust = 0.55        # how rusty
dirt = 0.3         # dirt in the valleys
sheets = [(0, 0, 9, 7, 0), (9, 0, 16, 9, 1), (16, 0, 24, 6, 2), (0, 7, 6, 16, 3), (6, 7, 14, 15, 4), (14, 6, 24, 14, 5), (0, 16, 10, 24, 6), (10, 15, 17, 24, 7), (17, 14, 24, 24, 8)]
@pixel(units=24, out="h1 id e nail")
def lay(x, y):
    best, me, ed = -9, 0, 0
    for i, (x0, y0, x1, y1, z) in enumerate(sheets):
        w1, h1 = (x1 - x0) / 2, (y1 - y0) / 2
        cx, cy = x0 + w1, y0 + h1
        px, py = x - cx, y - cy
        px, py = px - 24 * round(px / 24), py - 24 * round(py / 24)
        t = 0.05 * (rnd(z, 1, 3) - 0.5)
        u, v = px + t * py, py - t * px
        e = min(w1 + 0.7 - abs(u), h1 + 0.8 - abs(v))
        lvl = rnd(z, 2, 9)
        if e > 0 and lvl > best:
            best, me, ed = lvl, z + 1, e
    z = me - 1
    per = 0.75 + 0.35 * rnd(z, 3, 4)
    t = 0.05 * (rnd(z, 1, 3) - 0.5)
    c = 0.5 + 0.5 * cos(6.2831853 * round(24 / per) * x / 24)
    if rnd(z, 4, 4) > 0.8:
        c = smoothstep(c, 0.35, 0.65)
    n = 0
    k = 24 / round(24 / per)
    nx = x - 2 * k * round(x / (2 * k))
    ny = (y + 9 * floor(4 * rnd(z, 5, 4))) % 6 - 3
    n = smoothstep(hypot(nx, ny), 0.17, 0.10)
    return 0.55 * c + 0.45 * best, me, ed, n
w    = lay()
own  = tile_random(w.id, seed=1621).value
hue  = tile_random(w.id, seed=1622).value
soft = fbm(freq=5, octaves=9, gain=0.7, seed=1623)
run  = warp(aniso_noise(scale=(60, 4), octaves=5, gain=0.68, seed=1624), amount=0.012, freq=8, seed=1625)
fine = fbm(freq=60, octaves=6, gain=0.85, seed=1626)
d    = fine_detail(id=w.id, size=0.03, specks=0.4, pits=0.3, seed=1627)
coat = ramp(hue, [(0, "#8f9494"), (0.35, "#54798a"), (0.5, "#a3a6a3"), (0.7, "#7d8f74"), (0.85, "#9a9c98")], interpolation="constant") * (0.6 + 0.8 * d.tone)
r    = (0.6 * soft + 0.35 * run + 0.55 * own + 0.25 * fine + 0.25 * w.e.smoothstep(0.5, 0.0) - 1.25 + 0.75 * rust).smoothstep(0, 0.14)
red  = ramp((0.6 * fine + 0.5 * soft).clamp(), [(0.3, "#4f2c1e"), (0.5, "#7d4527"), (0.7, "#a5632f"), (0.9, "#bf8250")])
wall = mix(coat, red, r)
low  = 1 - w.h1.smoothstep(0.1, 0.5)
wall = mix(wall, "#4a3f34", (dirt * low * (0.4 + soft)).clamp(0, 0.7))
wall = mix(wall, "#3c2c24", w.nail) * (0.4 + 0.6 * w.e.smoothstep(0.0, 0.12))
material(relief=0.03, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.5, 0.92, r), height=w.h1 + 0.05 * fine * r + 0.12 * w.nail))
