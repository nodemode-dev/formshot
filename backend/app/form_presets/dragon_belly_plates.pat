# Dragon belly plates, 80 cm across: broad overlapping belly bands in pale horn and amber, a seam down the middle, small side scales between
horn = 0.5         # yellowing of the horn
@pixel(units=8, out="height id t side")
def belly(x, y):
    p = x / 4 - floor(x / 4)
    k = floor(x / 4) % 2
    c = abs(p - 0.5) * 2
    bend = 0.7 * c * c
    yy = y + bend + 0.5 * k
    if c < 0.72 + 0.05 * sin(y * 6.2832):
        j = floor(yy)
        t = yy - j
        e = min(t / 0.18, 1)
        md = smoothstep(c, 0.008, 0.025)
        return 0.25 + 0.55 * t - 0.6 * smoothstep(t, 0.93, 1.0) + 0.18 * (1 - c * c) - 0.1 * (1 - md) + 0.03 * rnd(j % 8, k, 911), 1 + j % 8 + 8 * k, t, 0
    best, me, tt = 0.1, 90, 0
    for m in range(3):
        for n in range(3):
            i, jj = floor(x * 2.5) + m - 1, floor(y * 2) + n - 1
            a, b = i % 20, jj % 16
            px, py = x * 2.5 - i - 0.5 - 0.5 * (b % 2), y * 2 - jj - 0.5
            d = hypot(px, py) / (0.62 + 0.1 * rnd(a, b, 912))
            if d < 1:
                hh = 0.2 + 0.25 * sqrt(1 - d * d) + 0.12 * py
                if hh > best:
                    best, me, tt = hh, 100 + a + 20 * b, 1 - d
    return best, me, tt, 1
s    = belly()
r    = tile_random(s.id, seed=913).value
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, cracks=0.3, seed=914)
lin  = aniso_noise(scale=(12, 160), octaves=4, gain=0.65, seed=915)
soft = fbm(freq=4, octaves=6, seed=916)
bel  = ramp(0.3 * r + 0.4 * lin + 0.3 * soft + 0.3 * (horn - 0.5), [(0.15, "#efe0b8"), (0.45, "#d8b474"), (0.8, "#a8743a")])
bel  = mix(bel, "#6d3f24", s.t.smoothstep(0.8, 0.98) * 0.7 + 0 * r)
sid  = mix("#6a2a22", "#a04530", 0.6 * r + 0.4 * s.t)
material(relief=0.07, tile_size=0.8, base=surface(albedo=mix(bel, sid, s.side) * (0.7 + 0.55 * d.tone), roughness=mix(0.36, 0.5, s.side) + 0.14 * lin, height=s.height + 0.02 * lin + 0.02 * d.height))
