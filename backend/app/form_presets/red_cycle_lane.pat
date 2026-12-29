# Red cycle lane, 2 m across: red coloured asphalt with a white edge line and a joint to the grey footway slabs, faded and rubbed
worn = 0.35        # wear of paint and colour
grime = 0.35       # dirt
@pixel(units=16, out="part id e")
def lay(x, y):
    x, y = (x + 2.5) % 16, (y + 0) % 16
    n = 0.02 * fbm(x, y, 0.4, 0.4, 3)
    if x < 9.6 + n:
        return (x > 0.55 + n and x < 1.35 + n) + 0, 1, 9
    if x < 10.6:
        k = floor(y / 4)
        return 2, 10 + k, min(min(y - 4 * k, 4 * k + 4 - y), min(x - 9.6, 10.6 - x))
    k = floor((y + 1.3) / 2.6666667)
    v = y + 1.3 - 2.6666667 * k
    return 3, 20 + k % 6, min(min(v, 2.6666667 - v), min(x - 10.6, 16 - x))
w    = lay()
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=1971)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1972)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0035, smallest=0.00088, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=1973)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=1974)
rock = ramp(tile_random(a.id, seed=1975).value, [(0, "#7d4236"), (0.333, "#9c5545"), (0.667, "#b57566"), (1, "#8d6a60")])
wall = mix("#6d3329", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
own  = tile_random(w.id, seed=1977).value
p1, p2, p3 = (w.part == 1).clamp(), (w.part == 2).clamp(), (w.part == 3).clamp()
wall = mix(wall, wall * mix("#ffffff", "#c9bdb4", 1) * 1.15, worn * soft)
r    = rub_off(a.height, area=p1, id=a.id, amount=worn * 0.45, size=0.003, seed=1978)
wall = mix(wall, "#dcd9cf" * (0.6 + 0.8 * fine.tone), r.coat)
slab = mix("#9a968d", "#b1aca1", own) * (0.55 + 0.9 * fine.tone)
kerb = mix("#7f7e7b", "#94928d", own) * (0.55 + 0.9 * fine.tone)
con  = max(p2, p3)
gap  = con * w.e.smoothstep(0.10, 0.05)
wall = mix(mix(mix(wall, slab, p3), kerb, p2), "#3c3730", 0.9 * gap)
wall = mix(wall, "#5b5347", grime * 0.6 * soft.smoothstep(0.45, 0.75))
material(relief=0.01, tile_size=2, base=surface(albedo=wall, roughness=0.9, height=mix(a.height + 0.06 * r.coat, 0.95 + 0.12 * own + 0.1 * p2 + 0.08 * fine.height, con) - 0.6 * gap))
