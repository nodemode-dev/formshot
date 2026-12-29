# Penitentes, 6 m across: field of tall leaning ice blades melted out of old snow high in the mountains, blue between
@pixel(units=9, out="h id")
def blade(x, y):
    h, id = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 9, gy % 9
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 24) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 25) - 0.5)
            q, w = rnd(a, b, 26), rnd(a, b, 27)
            t = 0.0 + 0.5 * (rnd(a, b, 28) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 9
            L, W = 0.34 + 0.3 * q, 0.15 + 0.1 * w
            e = abs(u) / L
            c = abs(v + 0.1 * (u * u) + 0.03 * noise(x, y, 0.2, 0.2, 21)) / W
            z = (1 - max(e ** 1.6, 0) - c * (0.85 + 0.3 * noise(u * 2 + a, v + b, 0.25, 0.8, 22))) * (0.55 + 0.45 * rnd(a, b, 23))
            if z > h:
                h, id = z, me
    return h, id
melt = 0.5         # wet shine on the blades
b    = blade()
r    = tile_random(b.id, seed=31).value
cup  = worley(scale=30, bend=0.3, seed=32).f1
grit = fbm(freq=100, octaves=4, gain=0.95, seed=33)
dirt = fbm(freq=5, octaves=7, gain=0.65, seed=34)
t    = b.h.smoothstep(0.02, 0.7)
col  = ramp(t, [(0, "#7fa6c0"), (0.3, "#b5cfdd"), (0.65, "#e0e9ed"), (1, "#f0f0ee")]) * (0.94 + 0.08 * grit)
col  = mix(col, "#8a7f72", (0.2 - t).smoothstep(0, 0.2) * dirt.smoothstep(0.45, 0.65) * 0.7)
material(relief=0.17, tile_size=6, base=surface(albedo=col, roughness=0.6 - 0.35 * melt * t + 0.1 * r, height=b.h + 0.05 * cup * (1 - t) + 0.012 * grit))
