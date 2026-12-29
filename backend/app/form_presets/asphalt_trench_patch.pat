# Patched asphalt, 3 m across: street dug up and mended again and again, black new strips with sealed edges over grey old road, square cuts
fresh = 0.6        # how black the patches are
worn = 0.4         # wear of the old road
cuts = [(2.0, -1, 5.2, 25, 1), (9.5, 4, 17.5, 10.5, 2), (0, 15.5, 24, 18.2, 3), (13.5, 12, 19, 21.5, 4), (19.5, 1.5, 22.5, 7, 5)]
@pixel(units=24, out="pat id e")
def lay(x, y):
    me, ed = 0, 9
    for i, (x0, y0, x1, y1, z) in enumerate(cuts):
        n = 0.05 * fbm(x, y, 1.5, 1.5, 3 + i, 5, 0.6)
        e = min(min(x - x0, x1 - x), min(y - y0, y1 - y)) + n
        if x0 == 0:
            e = min(y - y0, y1 - y) + n
        if y0 < 0:
            e = min(x - x0, x1 - x) + n
        if e > 0:
            me, ed = z, e
        else:
            ed = min(ed, -e)
    return me > 0, me, ed
w    = lay()
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=1911)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1912)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0042, smallest=0.00105, amount=1, large=0.4, proud=1, rough=0.8, expose=0.3 + 0.7 * raw * (1 - 0.5 * w.pat), seed=1913)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=1914)
rock = ramp(tile_random(a.id, seed=1915).value, [(0, "#55534f"), (0.333, "#7b7770"), (0.667, "#9b958a"), (1, "#66625d")])
wall = mix("#33312f", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
own  = tile_random(w.id, seed=1917).value
crk  = fractures(mode="lines", count=5, width=0.004, wiggle=0.6, branches=0.8, seed=1918).depth * (1 - w.pat)
old  = wall * mix(1.0, 1.35, worn)
new  = mix(wall * 0.8, "#2b2a2a" * (0.5 + fine.tone), fresh * (0.55 + 0.35 * own))
wall = mix(old, new, w.pat)
seal = w.e.smoothstep(0.17, 0.12) * (0.75 + 0.25 * cloud)
wall = mix(wall, "#232222", 0.9 * seal)
wall = mix(wall, "#262423", 0.8 * crk)
material(relief=0.009, tile_size=3, base=surface(albedo=wall, roughness=mix(0.92 - 0.1 * w.pat, 0.4, seal), height=a.height * (1 - 0.7 * seal) + w.pat * (0.25 * own + 0.1) + 0.45 * seal - 0.5 * crk))
