# Asteroid base floor, 3 m across: perforated steel walkway plates over drifted grey dust, round grips, boot-sanded paths, pebbles caught in the holes
dust = 0.5         # how much dust has blown in
@pixel(units=24, out="z hole e id")
def plate(x, y):
    i, j = floor(x / 6), floor(y / 12)
    px, py = x - 6 * i, y - 12 * j + 6 * (i % 2)
    py -= 12 * floor(py / 12)
    e = min(min(px, 6 - px), min(py, 12 - py))
    u = px - 0.5 * (floor(py / 0.8660254 * 0.866) % 2)
    a, b = px - floor(px) - 0.5, py - floor(py) - 0.5
    big = (floor(px) + floor(py)) % 2 == 0
    r = hypot(a, b)
    z = 0.6 * smoothstep(e, 0.05, 0.14)
    ho = 0
    if e > 0.45 and px > 1 and px < 5 and py > 1 and py < 11:
        if big:
            ho = smoothstep(r, 0.34, 0.3)
            z += 0.12 * smoothstep(abs(r - 0.38), 0.07, 0.02)
        else:
            z += 0.13 * smoothstep(r, 0.13, 0.06)
    c = hypot(min(px, 6 - px) - 0.5, min(py, 12 - py) - 0.5)
    z += 0.08 * smoothstep(c, 0.2, 0.16) - 0.08 * smoothstep(c, 0.08, 0.05)
    return z * (1 - ho), ho, e, 1 + i + 4 * ((j + (y - 12 * j + 6 * (i % 2) >= 12)) % 2)
s    = plate()
soft = fbm(freq=3, octaves=7, gain=0.62, seed=1431)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1432)
rk   = rocks(size=0.018, smallest=0.002, amount=0.6, rounding=0.4, seed=1433)
lev  = 0.12 + dust * (0.5 + 3.2 * (soft - 0.5)).clamp(0.1, 1.6)
du   = lev + 0.12 * rk.height + 0.03 * fine
sm   = (du - s.z).smoothstep(-0.01, 0.03)
r    = tile_random(s.id, seed=1434).value
sc   = scratches(count=300, length=(0.02, 0.15), width=0.0012, angle_spread=70, angle=90, breakup=0.4, seed=1435)
wm   = (1 - sm).threshold(0.5)
st   = mix("#8a8f93", "#adb1b2", 0.6 * r + 0.4 * fine)
dc   = mix("#8a8378", "#b8b0a2", (0.5 * fine + 0.5 * rk.height).clamp())
material(relief=0.03, tile_size=3.0, base=surface(albedo=mix(dc, st, wm), roughness=mix(0.92, 0.36 + 0.16 * fine + 0.14 * sc, wm), height=max(s.z, du) - 0.01 * sc, metallic=wm))
