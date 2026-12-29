# Carpet planks, 1 m across: long narrow carpet tiles laid in brick bond with random line patterns like bar codes, charcoal, moss and stone
contrast = 0.6     # difference between the lines
@pixel(units=200, out="height id color seam")
def planks_(x, y):
    u = floor(x / 25)
    o = 100 * rnd(u, 1, 271)
    v = floor((y + o) / 100)
    who = u + 8 * (v % 2)
    a, b = x - 25 * u, (y + o) % 100
    i, j = floor(x), floor(y)
    f, g = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 2.8 * (f * f + g * g), 0))
    long_ = floor(b / 5) if rnd(who, 3, 272) < 0.0 else floor((b + 9 * rnd(i, who, 273)) / (6 + 40 * rnd(i, who, 274)))
    k = rnd(i + 200 * who, long_, 275)
    c = ("#4b4d50" if k < 0.45 else "#6f7274") if who % 3 > 0 else ("#5c6146" if k < 0.5 else "#84876a")
    c = mix("#606264", c, contrast * 1.2)
    if k > 0.86:
        c = mix(c, "#b9b3a3", contrast)
    e = min(min(a, 25 - a), min(b, 100 - b))
    return z * smoothstep(e, 0, 1.0), 1 + i + 200 * j, c, smoothstep(e, 0.8, 0.2)
l    = planks_()
r    = tile_random(l.id, seed=276).value
fuzz = fbm(freq=200, octaves=4, gain=1.0, seed=277)
material(relief=0.004, tile_size=1.0, base=surface(albedo=mix(l.color * (0.5 + 0.3 * l.height + 0.4 * fuzz + 0.15 * r), "#2a2b2d", 0.7 * l.seam), roughness=0.95 - 0.04 * r, height=0.65 * l.height + 0.15 * r + 0.15 * fuzz))
