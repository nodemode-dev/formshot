# Longwool sheep ringlets, 40 cm across: lustrous ropes of wool wound like corkscrews, hanging in rows
lustre = 0.6       # silky shine
@pixel(units=12, out="height id turn t")
def curls(x, y):
    best, me, tn, tt = 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 3) - k
        for g in range(5):
            i = floor(x) + g - 2
            u, v = i % 12, j % 4
            t = (y / 3 - j - rnd(u, v, 521)) / 2.4
            if t > 0 and t < 1:
                a = 24 * t + 6.28 * rnd(u, v, 522)
                c = x - i - rnd(u, v, 523) - 0.2 * sin(a) * smoothstep(t, 0, 0.3)
                w = 0.4 * (1 - t ** 6) * smoothstep(t, -0.02, 0.16)
                if abs(c) < w:
                    z = 0.15 + 0.3 * t + 0.3 * sqrt(1 - (c / w) ** 2) + 0.17 * cos(a) + 0.15 * rnd(u, v, 524)
                    if z > best:
                        best, me, tt = z, 1 + u + 12 * v, t
                        tn = 0.5 + 0.5 * sin(26 * (c / w) + a + 3 * noise(c, t, 0.3, 0.2, 525))
    return best, me, tn, tt
s    = curls()
r    = tile_random(s.id, seed=531).value
fine = fbm(freq=100, octaves=4, gain=0.85, seed=532)
col  = ramp(0.75 * s.height + 0.2 * r, [(0.1, "#6b5a44"), (0.4, "#b8a585"), (0.7, "#ddd0b4"), (1, "#efe7d5")]) * (0.68 + 0.32 * s.turn + 0.1 * fine)
material(relief=0.065, tile_size=0.4, base=surface(albedo=col, roughness=(0.75 - 0.4 * lustre * s.turn).clamp(), height=0.85 * s.height + 0.07 * s.turn))
