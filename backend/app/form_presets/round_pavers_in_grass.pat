# Round slabs in grass, 2 m across: cast concrete discs of three sizes let into a lawn, washed pebble faces, blades leaning over their rims
overgrown = 0.45   # grass over the rims
dry = 0.25         # dry grass
@pixel(units=10, out="e id")
def lay(x, y):
    best, me = -9, 0
    pts = [(2.3, 2.2, 1.95), (6.9, 1.6, 1.35), (5.3, 5.0, 1.75), (1.4, 6.4, 1.25), (8.6, 4.9, 1.1), (3.2, 8.9, 1.2), (7.6, 8.2, 1.9), (9.6, 7.0, 0.0)]
    for i, (cx, cy, r) in enumerate(pts):
        dx, dy = x - cx, y - cy
        dx, dy = dx - 10 * round(dx / 10), dy - 10 * round(dy / 10)
        e = r - hypot(dx, dy)
        if e > best:
            best, me = e, i + 1
    return best, me
w    = lay()
own  = tile_random(w.id, seed=2101).value
k    = aggregate(size=0.008, smallest=0.003, amount=0.85, large=0.5, proud=0.6, angular=0.1, rough=0.2, seed=2102)
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=2103)
on   = w.e.smoothstep(0, 0.03)
rim  = w.e.smoothstep(0.20, 0.14)
peb  = ramp(tile_random(k.id, seed=2104).value, ["#8d8579", "#c0b5a0", "#6f6a66", "#d6cdba", "#9c7a62"])
disc = mix("#a39c8e", peb, 0.85 * k.stone * (1 - rim)) * (0.55 + 0.9 * d.tone) * (0.9 + 0.2 * own)
gdn  = (1 - w.e.smoothstep(0.02, 0.03 + 0.35 * overgrown)).clamp()
u1   = plants(density=gdn, habit="grass", count=5000, size=0.045, leaf=0.0019, fullness=0.12, dead=0.5 * dry, seed=2105)
u2   = plants(density=gdn, habit="grass", count=4000, size=0.055, leaf=0.0021, fullness=0.1, dead=dry, seed=2106)
o1   = u1.height.smoothstep(0.04, 0.1)
o2   = u2.height.smoothstep(0.04, 0.1)
r1, r2 = tile_random(u1.id, seed=2107).value, tile_random(u2.id, seed=2108).value
wall = mix("#35401d" * (0.5 + d.tone), disc, on)
wall = mix(wall, mix(mix("#40591f", "#66812f", r1), "#a99c57", u1.dry) * (0.6 + 0.4 * u1.leaf), o1)
wall = mix(wall, mix(mix("#4d6a26", "#83a041", r2), "#c0b06a", u2.dry) * (0.65 + 0.5 * u2.leaf), o2)
material(relief=0.025, tile_size=2, base=surface(albedo=wall, roughness=0.9, height=0.45 * on - 0.08 * rim * on + 0.10 * k.height * on + 0.25 * max(u1.height, u2.height)))
