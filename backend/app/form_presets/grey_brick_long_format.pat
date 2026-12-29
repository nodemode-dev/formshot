# Grey brick, 1.5 m across: long thin bricks set on end, each row a third higher than the last, cool grey concrete brick
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=1, out="height id uv")
def lay(x, y):
    x, y = y, x
    v = y * 21
    j = floor(v)
    u = x * 3 + 0.3333 * (j % 3)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 3, min(b, 1 - b) / 21) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.0025, 0.0055), 1 + i % 3 + 3 * j, (a, b)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#7b7b79"), (0.33, "#8f8e8b"), (0.67, "#6a6a69"), (1.0, "#a3a19c")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#b7b3ab", "#b7b3ab", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=6))
material(relief=0.008, tile_size=1.5, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
