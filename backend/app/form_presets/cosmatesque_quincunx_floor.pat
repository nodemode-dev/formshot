# Cosmatesque floor with five roundels, 2.6 m across: porphyry and serpentine discs looped by bands of tiny triangles in white marble, medieval church of rome
polish = 0.6       # how much shine is left
veins  = 0.35       # how strongly the stone is veined
shades = ["#dcd6c8", "#6a2c33", "#3a5e4b", "#ddd3bb", "#7a3036", "#40604a", "#c0934a"]
@pixel(units=2, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    p, q = 2 * (x - i) - 1, 2 * (y - j) - 1
    u, v = abs(p) - 0.53, abs(q) - 0.53
    r0, r1 = hypot(p, q), hypot(u, v)
    mid = r0 < 0.44 and not (r1 < 0.355)
    r, a = r1, atan2(v, u) / 6.2831853
    if r0 < r1 * 1.02:
        r, a = r0, atan2(q, p) / 6.2831853
    e, k, me = 0, 0, 1
    corner = 1 + (p > 0) + 2 * (q > 0) + 4 * (r0 < r1 * 1.02)
    if r < 0.225:
        k, e = 1 + (corner % 2) + 0, 0.225 - r
        if r0 < r1:
            k = 1
        me = 10 + corner
    elif r < 0.245:
        k, e, me = 0, min(r - 0.225, 0.245 - r), 30 + corner
    elif r < 0.335:
        t = a * 26
        z = (r - 0.245) / 0.09
        f = t - floor(t)
        up = abs(f - 0.5) * 2 < 1 - z
        k = 3 * (up) + (1 - up) * (4 + (floor(t) + 26) % 2)
        e = min(min(z, 1 - z) * 0.09, abs(1 - z - abs(f - 0.5) * 2) * 0.026)
        me = 100 + floor(t) + 13 + 64 * up + 128 * corner
    elif r < 0.36:
        k, e, me = 0, min(r - 0.335, 0.36 - r), 50 + corner
    else:
        b = max(abs(p), abs(q))
        if b > 0.93:
            k, e, me = 0, b - 0.93, 70
        else:
            c, d = (p + q) * 9, (p - q) * 9
            f, g = floor(c), floor(d)
            k = 3 + (f + g + 40) % 2 * (1 + 2 * ((f + 40) % 2))
            e = min(min(min(c - f, f + 1 - c), min(d - g, g + 1 - d)) / 12.7, min(r - 0.36, 0.93 - b))
            me = 1500 + f + 20 + 41 * (g + 20)
    return smoothstep(e, 0.002, 0.007), me + 5000 * (i + 2 * j), e, shades[k], (p, q)
t    = lay()
r    = tile_random(t.id, seed=466).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=424)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=310), amount=0.05, freq=6, octaves=4, seed=259).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=105)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=687).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=2.6, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
