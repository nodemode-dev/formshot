# Black brick, 1.2 m across: basketweave of pairs, charcoal clay in dark mortar
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=6, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 2)
    f = b * 2 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 2)
    return smoothstep(e, 0.016, 0.016 + 0.0224), 1 + n + 2 * (i + 6 * j), (a, f)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#232325"), (0.33, "#2f2f32"), (0.67, "#3b3a3c"), (1.0, "#1c1c1e")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#4a4844", "#4a4844", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=6))
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
