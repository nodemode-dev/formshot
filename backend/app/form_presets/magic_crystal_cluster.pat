# Crystal cluster, 40 cm across: violet prisms grown out of each other, clear ridges, light held inside
glow = 0.5         # inner light
@pixel(units=8, out="height id facet core")
def gems(x, y):
    best, me, fc, co = -9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 8) % 8, (j + 8) % 8
            px, py = x - i - rnd(u, v, 1), y - j - rnd(u, v, 2)
            an = 6.2832 * rnd(u, v, 3)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            ln, wd = 0.5 + 0.8 * rnd(u, v, 4), 0.2 + 0.22 * rnd(u, v, 5)
            lift = 0.35 + 0.65 * rnd(u, v, 6)
            roof = 1 - abs(qy) / wd
            tip = (ln - qx) / 0.35
            back = (qx + ln) / 0.5
            z = min(min(roof, tip), min(back, 0.75))
            if z > 0:
                h = lift * 0.6 + 0.4 * z + 0.12 * qx / ln
                if h > best:
                    best, me, co = h, 1 + u + 8 * v, z
                    fc = 0
                    if z == roof:
                        fc = 1 + (qy > 0)
                    elif z == tip:
                        fc = 3
    return max(best, 0), me, fc, co
g    = gems()
r    = tile_random(g.id, seed=1).value
fine = fbm(freq=30, octaves=6, gain=0.7, seed=2)
flaw = fbm(freq=9, octaves=6, gain=0.6, mode="ridged", seed=3).smoothstep(0.72, 1)
tone = 0.3 * r + 0.12 * g.facet + 0.25 * fine + 0.2 * g.core
col  = ramp(tone, [(0.1, "#2f1a66"), (0.4, "#6a3fb8"), (0.7, "#a884ea"), (1, "#e6dcff")])
col  = mix(col, "#efe8ff", flaw * 0.4)
material(relief=0.09, tile_size=0.4, base=surface(albedo=col, roughness=0.07 + 0.08 * fine, height=g.height + 0.006 * fine, emissive="#8a4dff" * (1 - g.core).clamp().pow(2) * g.height * glow * 1.6))
