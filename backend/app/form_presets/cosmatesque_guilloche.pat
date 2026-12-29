# Cosmatesque inlay, 1.6 m across: medieval marble work: discs of purple and green porphyry held in winding white bands, small triangle mosaic between

old = 0.4          # wear and dirt of eight centuries
@pixel(units=4, out="kind id edge")
def cosma(x, y):
    i, j = floor(x), floor(y)
    best, kind, who = 9, 0, 0
    for m in range(3):
        for n in range(3):
            a, b = i + m - 1, j + n - 1
            r = hypot(x - a - 0.5, y - b - 0.5)
            if r < best:
                best = r
                who = 1 + (a + 8) % 4 + 4 * ((b + 8) % 4)
    ww = 0.075
    e = 1
    if best < 0.36:
        return 1, who, smoothstep(0.36 - best, 0, 0.012)
    if best < 0.36 + ww:
        k = floor((atan2(y - floor(y) - 0.5, x - floor(x) - 0.5) / 6.2832 + 0.5) * 6)
        return 2, 20 + k + 8 * who, min(smoothstep(best - 0.36, 0, 0.01), smoothstep(0.36 + ww - best, 0, 0.01))
    s, t = x * 8, y * 8
    p, q = floor(s), floor(t)
    f, g = s - p, t - q
    up = (f + g > 1) if (p + q) % 2 == 0 else (f - g > 0)
    dd = abs(f + g - 1) if (p + q) % 2 == 0 else abs(f - g)
    e = min(min(min(f, 1 - f), min(g, 1 - g)), dd * 0.7)
    e = min(e, (best - 0.36 - ww) * 8)
    return (3 if up else 4), 200 + (p + 32) % 32 + 32 * ((q + 32) % 32) + (1100 if up else 0), smoothstep(e, 0.02, 0.1)
c = cosma()
flow = vec2(fbm(freq=3, octaves=5, seed=1571) - 0.5, fbm(freq=3, octaves=5, seed=1572) - 0.5)
vein = warp(fbm(freq=4, octaves=8, gain=0.58, mode="ridged", seed=1573), by=flow, amount=0.2)
cloud = fbm(freq=11, octaves=7, gain=0.64, seed=1574)
own = tile_random(c.id, seed=1576).value
two = tile_random(c.id, seed=1577).value
d = fine_detail(id=c.id, size=0.02, specks=0.4, pits=0.1, seed=1578)
fleck = scatter(count=5000, shape="chip", size=0.0035, scale=(0.3, 1), profile="flat", seed=1579)
disc = mix(mix("#5a2438", "#7a3a4c", cloud), mix("#24483a", "#3c6a54", cloud), own > 0.5)
disc = mix(disc, mix("#d8aaa6", "#b5cfa8", own > 0.5), 0.8 * (fleck > 0.25))
white = mix(mix("#d9d3c5", "#ece7db", own), "#aaa69e", 0.6 * vein.smoothstep(0.65, 1))
dark_ = ramp(two, [(0, "#6b2b3c"), (0.4, "#2c5342"), (0.75, "#b2512f"), (0.9, "#2b2a2c")], interpolation="constant")
pale = ramp(two, [(0, "#e6dfce"), (0.6, "#d7a94c"), (0.85, "#c9c2b2")], interpolation="constant")
stone = mix(mix(mix(disc, white, c.kind == 2), dark_, c.kind == 3), pale, c.kind == 4) * (0.7 + 0.6 * d.tone)
gone = (0.12 * old - own).smoothstep(0, 0.01) * (c.kind > 2)
stone = mix(stone, "#8f8370", max(1 - c.edge, gone) * 0.85)
stone = mix(stone, "#7d6f58", 0.35 * old * cloud.smoothstep(0.5, 0.7))
material(relief=0.0025, tile_size=1.6, base=surface(albedo=stone, roughness=0.2 + 0.25 * old * d.tone + 0.45 * max(1 - c.edge, gone), height=0.5 + 0.1 * d.height + 0.12 * own - 0.35 * max(1 - c.edge, gone)))
