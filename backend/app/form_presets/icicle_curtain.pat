# Icicle curtain, 2 m across: rows of icicles grown together in front of dark rock, ribbed and tapering to points, milky at the root
frost = 0.4        # white frost on the ice
@pixel(units=8, out="h id tip")
def drip(x, y):
    h, me, tp = 0, 0, 0
    for k in range(2):
        yy = y / 8 * 2 + 0.5 * k + 0.23
        row = floor(yy)
        f = yy - row
        for i in range(-1, 2):
            n = 16 if k == 0 else 24
            g = floor(x * n / 8) + i
            m, o = g % n, row % 2
            cx = (g + 0.5 + 0.5 * (rnd(m, o + 4 * k, 61) - 0.5)) * 8 / n + 0.03 * noise(x, y, 0.8, 0.5, 62)
            L = 0.35 + 0.6 * rnd(m, o + 4 * k, 63) ** 1.4
            s = f / L
            if s < 1:
                wd = (0.5 + 0.35 * rnd(m, o + 4 * k, 64)) * 8 / n * (1 - s) ** 0.75 * (1 + 0.1 * sin(f * 90 + 3 * m)) + 0.02
                e = abs(x - cx) / wd
                if e < 1:
                    z = sqrt(1 - e * e) * (0.25 + 0.75 * wd) + 0.22 * k + 0.1 * rnd(m, o, 65)
                    if z > h:
                        h, me, tp = z, 1 + m + 32 * o + 64 * k, s
    return h, me, tp
s    = drip()
r    = tile_random(s.id, seed=66).value
rk   = broken_plates(size=0.2, stretch=1.8, amount=0.8, small=0.6, seed=67)
d    = fine_detail(size=0.025, specks=0.4, pits=0.3, seed=68)
v    = aniso_noise(scale=(90, 8), octaves=4, gain=0.6, seed=69)
on   = s.h.smoothstep(0.01, 0.06)
rock = mix("#3a3b3a", "#5e5a52", d.tone) * (0.7 + 0.6 * rk.height)
ice  = ramp(0.45 * s.h + 0.35 * v + 0.2 * r, [(0.15, "#6d9ab2"), (0.45, "#a3c3d1"), (0.75, "#dbe7eb")])
ice  = mix(ice, "#eff0ee", ((1 - s.tip).pow(2) * 0.7 + (d.tone - 0.5) * 0.6 + frost - 0.5).clamp())
ice  = mix(rock, ice, 0.55 + 0.45 * s.h.smoothstep(0.1, 0.5))
material(relief=0.12, tile_size=2, base=surface(albedo=mix(rock, ice, on), roughness=mix(0.8, 0.08 + 0.3 * frost * v, on), height=mix(0.12 * rk.height, 0.2 + 0.8 * s.h + 0.02 * v, on)))
