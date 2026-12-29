# Painted white brick, 1.2 m across: each course a quarter further on, thick white paint gone soft over the joints
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 16
    j = floor(v)
    u = x * 6 + 0.25 * (j % 4)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 6, min(b, 1 - b) / 16) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.00225, 0.00825), 1 + i % 6 + 6 * j, (a, b)
t    = lay()
r, q = tile_random(t.id, seed=8).value, tile_random(t.id, seed=9).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.2, cracks=0.2, seed=10)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=11)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#dcdad3"), (0.33, "#e8e6df"), (0.67, "#d0cec6"), (1.0, "#eeece6")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.35)
mort = mix("#d3d1c9", "#d3d1c9", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=12))
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(mort, clay, face), roughness=0.62 + 0.1 * d.tone, height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
