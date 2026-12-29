# Raccoon tail, 30 cm across: bushy rings of black and grizzled grey, long hair reaching over each border
contrast = 0.8     # black against grey
@pixel(units=38, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(5):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.5833) - k
            u, v = i % 38, j % 24
            t = (y / 1.5833 - j - rnd(u, v, 241)) / 3.6
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 242) - 0.9 * (2 * rnd(u, v, 243) - 1) * t * t
                w = 0.45 * (1 - t) ** 0.6 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 244)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 38 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.18, 0.9, me % 97 + 241)

f    = locks()
r    = tile_random(f.id, seed=251).value
@pixel(units=1, out="bar")
def hoops(x, y):
    v = y * 4 + 0.12 * noise(x, y, 0.3, 0.3, 252)
    v = v - floor(v)
    return smoothstep(v, 0.0, 0.06) * smoothstep(v, 0.42, 0.34)
bar  = warp(hoops(), by=vec2(0 * f.t, f.t + 0.5 * f.s - 0.7), amount=0.075)
pale = ramp(f.t + 0.4 * (f.s - 0.5), [(0.1, "#8b7d6a"), (0.5, "#c4b7a1"), (0.8, "#ded5c4"), (1, "#57504a")])
dark = mix("#2e2a28", "#5a4d43", 0.5 * f.s + 0.3 * r)
material(relief=0.035, tile_size=0.3, base=surface(albedo=mix(pale, dark, bar * contrast) * (0.7 + 0.45 * f.s), roughness=0.82, height=0.8 * f.height + 0.15 * f.s))
