# Rhodochrosite, 12 cm across: slices of rose-pink stalactites: scalloped rings in raspberry, salmon and white round small dark hearts

rings_ = 7         # rings in a slice (4 to 12)
@pixel(units=4, out="z id edge")
def drip(x, y):
    f1, f2, who = 9, 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 3105) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 3106) - 0.5)
            r, th = hypot(px, py), atan2(py, px)
            n = 7 + floor(6 * rnd(u, v, 3101))
            sc = abs(sin(th * n * 0.5 + 6 * rnd(u, v, 3102)))
            z = r * (1.13 - 0.2 * sc * smoothstep(r, 0.05, 0.4)) - 0.16 * rnd(u, v, 3103) + 0.012 * fbm(x, y, 0.2, 0.2, 3104, 3)
            if z < f1:
                f2, f1, who = f1, z, me
            elif z < f2:
                f2 = z
    return f1, who, f2 - f1
s = drip()
@pixel(units=32, out="wide thin")
def ring_(x, y, z, who):
    return noise(z * rings_ * 2.2, who * 0.2, 0.9, 3, 3111), noise(z * rings_ * 2.2, who * 0.4, 0.2, 3, 3112)
r = ring_(s.z, s.id)
d = fine_detail(size=0.015, specks=0.3, pits=0.03, seed=3113)
ray = fbm(freq=30, octaves=4, gain=0.65, seed=3114)
stone = ramp(0.52 + 0.5 * r.wide + 0.2 * r.thin + 0.1 * (ray - 0.5), [(0.06, "#a8283f"), (0.26, "#d0586a"), (0.44, "#e88f92"), (0.6, "#f0c8be"), (0.74, "#efe6dc"), (0.92, "#e09a8c")])
seam = (0.03 - s.edge).smoothstep(0, 0.02)
stone = mix(stone, "#7f2436", 0.45 * seam) * (0.8 + 0.4 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
