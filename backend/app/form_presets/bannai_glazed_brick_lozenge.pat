# Bannai brick and tile work, 2 m across: buff bricks with turquoise and cobalt glazed ends that draw lozenges, timurid facade
worn = 0.15         # how far feet have paled it
vary = 0.45         # how much one piece differs from the next
shades = ["#b98f63", "#1f9399", "#1f3f87"]
@pixel(units=32, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = i, i + 1
    glazed = (i + j) % 8 == 0 or (i - j + 32) % 8 == 0
    if not glazed:
        for q in range(7):
            if (a - 1 + j) % 8 != 0 and (a - 1 - j + 64) % 8 != 0:
                a = a - 1
            if (b + j) % 8 != 0 and (b - j + 64) % 8 != 0:
                b = b + 1
        c = a + floor((b - a) / 2)
        if b - a > 4:
            if i < c:
                b = c
            else:
                a = c
    cx = (a + b) / 2
    e = min(min(x - a, b - x), min(y - j, j + 1 - y))
    k = 0
    if glazed:
        k = 1 + (i + j + 32) % 8 % 2
        if (i + j) % 8 == 0:
            k = 2
    return smoothstep(e, 0.04, 0.14), 1 + (floor(cx) + 64) % 32 + 32 * j, e, shades[k], (0.1 * (x - cx), y - j - 0.5)
t    = lay()
r    = tile_random(t.id, seed=433).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=439)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=293).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#a3907a", "#c7b69e", d.tint)
material(relief=0.006, tile_size=2, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.62 - 0.1 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
