# Kerb and gutter, 2.4 m across: granite kerb stones between a slab footway and the road, two rows of gutter setts, leaves and grit washed together
litter = 0.4       # grit and leaves in the gutter
worn = 0.4         # chipped kerb edges
@pixel(units=24, out="part id e lvl")
def lay(x, y):
    x, y = (x + 0) % 24, (y + 3) % 24
    if y < 10:
        j = floor(y / 5)
        u = (x + 4 * (j % 2)) % 24
        i = floor(u / 8)
        a, b = u - 8 * i, y - 5 * j
        return 0, 1 + i + 3 * j, min(min(a, 8 - a), min(b, 5 - b)), 1
    if y < 11.6:
        i = floor((x + 3) / 12)
        a, b = x + 3 - 12 * i, y - 10
        return 1, 20 + i % 2, min(min(a, 12 - a), min(b, 1.6 - b)) , 1
    if y < 14.2:
        j = floor((y - 11.6) / 1.3)
        u = (x + 1 * (j % 2)) % 24
        i = floor(u / 2)
        a, b = u - 2 * i, y - 11.6 - 1.3 * j
        return 2, 40 + i + 12 * j, min(min(a, 2 - a), min(b, 1.3 - b)), 0
    if y > 22.4:
        i = floor((x + 7) / 12)
        a, b = x + 7 - 12 * i, y - 22.4
        return 1, 30 + i % 2, min(min(a, 12 - a), min(b, 1.6 - b)), 0.35
    return 3, 90, min(22.4 - y, 9), 0.08
w    = lay()
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=2041)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=2042)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0035, smallest=0.00088, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=2043)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=2044)
rock = ramp(tile_random(a.id, seed=2045).value, [(0, "#55534f"), (0.333, "#7b7770"), (0.667, "#9b958a"), (1, "#66625d")])
wall = mix("#33312f", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
own  = tile_random(w.id, seed=2047).value
d    = fine_detail(id=w.id, size=0.025, specks=0.55, pits=0.35, seed=2048)
p0, p1, p2, p3 = (w.part == 0).clamp(), (w.part == 1).clamp(), (w.part == 2).clamp(), (w.part == 3).clamp()
slab = mix("#a19b8f", "#b9b3a6", own) * (0.5 + d.tone)
gran = palette(id=w.id, colors=["#8b8a88", "#a3a09a", "#77767a", "#b1aaa2"], size=0.01, speckle=0.8, seed=2049) * (0.5 + d.tone)
e1   = w.e + 0.08 * worn * (fbm(freq=20, octaves=6, gain=0.68, seed=2050) - 0.5)
gap  = (1 - p3) * e1.smoothstep(0.10, 0.04)
wall = mix(mix(wall, slab, p0), gran, max(p1, p2))
wall = mix(wall, "#4a4336", 0.9 * gap)
low  = max(p2, 0)
grit = rocks(density=litter * low.blur(0.02) * 1.2, size=0.006, smallest=0.002, amount=0.9, seed=2051)
wall = mix(wall, ramp(tile_random(grit.id, seed=2052).value, ["#6d6353", "#a1947c", "#4f463a"]), (1 - grit.ground) * (1 - w.lvl).smoothstep(0.5, 0.9))
leaf = scatter(density=(litter * low.blur(0.025) * 1.6).clamp(), count=90, shape="leaf", size=0.022, scale=(0.5, 1), aspect=0.55, profile="flat", seed=2053)
ol   = leaf.height.smoothstep(0.1, 0.2)
wall = mix(wall, ramp(tile_random(leaf.id, seed=2054).value, ["#9b5f2b", "#c19345", "#6f4a2b", "#a87a3c"]), ol)
lip  = p1 * e1.smoothstep(0.05, 0.35)
material(relief=0.045, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.92, 0.75, p1), height=0.62 * w.lvl + p3 * 0.12 * a.height + p2 * (0.02 + 0.09 * w.e.smoothstep(0, 0.4)) + 0.08 * lip - 0.10 * gap + 0.02 * d.height + 0.03 * ol))
