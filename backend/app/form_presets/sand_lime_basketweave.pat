# Sand-lime brick, 1.2 m across: woven of whole bricks around half ones, pale smooth sand-lime
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=12, out="height id uv mid")
def lay(x, y):
    i, j = floor(x / 3), floor(y / 3)
    a, b = x - 3 * i, y - 3 * j
    if (i + j) % 2 > 0.5:
        a = 3 - a
    k, p, q, w, h = 4, a - 1, b - 1, 1, 1
    if a < 2 and b < 1:
        k, p, q, w, h = 0, a, b, 2, 1
    elif a >= 2 and b < 2:
        k, p, q, w, h = 1, b, a - 2, 2, 1
    elif a >= 1 and b >= 2:
        k, p, q, w, h = 2, a - 1, b - 2, 2, 1
    elif a < 1 and b >= 1:
        k, p, q, w, h = 3, b - 1, a, 2, 1
    e = min(min(p, w - p), min(q, h - q))
    return smoothstep(e, 0.03, 0.075), 1 + k + 5 * (i + 4 * j), (p / w, q / h), k == 4
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#d3cdbd"), (0.33, "#ddd8ca"), (0.67, "#c6bfae"), (1.0, "#e6e2d7")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#b9b4a8", "#b9b4a8", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=6))
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
