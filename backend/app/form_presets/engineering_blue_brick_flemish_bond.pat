# Blue engineering brick, 1.3 m across: Flemish bond, long and short in turn, dense blue-grey clay with a slight sheen
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=6, out="height id uv")
def lay(x, y):
    v = y * 16 / 6
    j = floor(v)
    u = (x + 0.75 * (j % 2)) / 1.5
    i = floor(u)
    a, w, h = (u - i) * 1.5, 1, 0
    if a > 1:
        a, w, h = a - 1, 0.5, 1
    b = (v - j) * 0.375
    e = min(min(a, w - a), min(b, 0.375 - b)) + 0.012 * fbm(x, y, 0.2, 0.2, 3)
    return smoothstep(e, 0.022, 0.05), 1 + h + 2 * ((i + 8) % 4 + 4 * j), (a / w, b / 0.375)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#3b434f"), (0.33, "#4a5361"), (0.67, "#2f3641"), (1.0, "#5a5f6a")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#8a8780", "#8a8780", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=6))
material(relief=0.008, tile_size=1.3, base=surface(albedo=mix(mort, clay, face), roughness=mix(0.95, 0.5 + 0.12 * d.tone, face), height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
