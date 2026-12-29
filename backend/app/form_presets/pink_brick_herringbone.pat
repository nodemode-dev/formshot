# Handmade pink brick, 1.3 m across: herringbone set upright, rose clay with sandy creases
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
@pixel(units=16, out="height id uv")
def lay(x, y):
    x, y = x + y, x - y
    i, j = floor(x), floor(y)
    k = (i - j) % 8
    if k < 4:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 7 - k, x - i, i, j - 7 + k, 1
    e = min(min(a, 4 - a), min(b, 1 - b))
    return smoothstep(e, 0.03, 0.03 + 0.04), 1 + o + 2 * ((s + 16) % 16 + 16 * ((t + 16) % 16)), (a / 4, b)
t    = lay()
r, q = tile_random(t.id, seed=8).value, tile_random(t.id, seed=9).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=10)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=11)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#c48b78"), (0.33, "#d3a08c"), (0.67, "#b47865"), (1.0, "#dcb3a0")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#d6cdbf", "#d6cdbf", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=12))
material(relief=0.008, tile_size=1.3, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.5 + 0.25 * q) + 0.12 * d.height + 0.08 * soft))
