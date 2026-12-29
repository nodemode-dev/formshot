# Energy web, 1.5 m across: branching arcs of blue white lightning strung between glowing nodes over dark glass, thin sparks along the threads
power = 0.6        # brightness
@pixel(units=6, out="arc nod")
def web(x, y):
    xx = x + 0.2 * noise(x, y, 0.8, 0.8, 1301) + 0.1 * noise(x, y, 0.3, 0.3, 1302) + 0.05 * noise(x, y, 0.12, 0.12, 1303)
    yy = y + 0.2 * noise(x, y, 0.8, 0.8, 1304) + 0.1 * noise(x, y, 0.3, 0.3, 1305) + 0.05 * noise(x, y, 0.12, 0.12, 1306)
    arc, nod = 0, 0
    for m in range(4):
        for n in range(4):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a, b = i % 6, j % 6
            px, py = i + 0.2 + 0.6 * rnd(a, b, 1307), j + 0.2 + 0.6 * rnd(a, b, 1308)
            nod = max(nod, 0.02 / (0.02 + (hypot(x - px, y - py) / (0.4 + 0.6 * rnd(a, b, 1309))) ** 2))
            for k in range(3):
                di, dj = 1, 0
                if k == 1:
                    di, dj = 0, 1
                if k == 2:
                    di, dj = 1, 1
                a2, b2 = (i + di) % 6, (j + dj) % 6
                qx, qy = i + di + 0.2 + 0.6 * rnd(a2, b2, 1307), j + dj + 0.2 + 0.6 * rnd(a2, b2, 1308)
                s = rnd(a + 7 * k, b, 1310)
                if s > 0.35:
                    d, t = line(xx, yy, px, py, qx, qy)
                    arc = max(arc, 0.012 * s / (0.012 * s + d * d * 6) * s)
    return arc, nod
s    = web()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1311)
v    = (s.arc.smoothstep(0.1, 0.95) + 0.8 * s.nod.pow(1.5)).clamp()
sp   = scatter(density=s.arc, count=1500, size=0.0028, scale=(0.3, 1), softness=1, outline="clean", seed=1313).height
em   = ramp(v, [(0, "#04040c"), (0.25, "#141a70"), (0.55, "#2f6cf0"), (0.8, "#8fd0ff"), (1, "#f0f8ff")])
material(relief=0.008, tile_size=1.5, base=surface(albedo=mix(mix("#22252f", "#2c3348", soft), "#dfeaf0", v), roughness=0.1 + 0.2 * soft.smoothstep(0.5, 0.7), height=0.4 + 0.3 * v + 0.02 * soft, emissive=(em * (0.3 + v) * 2.6 + "#a0d0ff" * sp * 1.5) * power))
