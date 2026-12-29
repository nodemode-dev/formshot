# Merino fleece, 12 cm across: parted creamy staples, every fibre in the same tight wave, grease-gold at the base
grease = 0.5       # yellow lanolin
@pixel(units=9, out="height id wave t")
def staples(x, y):
    best, me, wv, tt = 0, 0, 0, 0
    for k in range(3):
        j = floor(y * 5 / 9) - k
        for g in range(5):
            i = floor(x) + g - 2
            u, v = i % 9, j % 5
            t = (y * 5 / 9 - j - 0.7 * rnd(u, v, 501)) / 1.75
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 502) - 0.5 * (rnd(u, v, 503) - 0.5) * t
                c += 0.06 * sin(75 * t + 6 * rnd(u, v, 504))
                w = 0.62 * (1 - t ** 5) * smoothstep(t, -0.1, 0.15)
                if abs(c) < w:
                    z = 0.2 + 0.3 * t + 0.35 * sqrt(1 - (c / w) ** 2) + 0.15 * rnd(u, v, 505)
                    if z > best:
                        best, me, tt = z, 1 + u + 9 * v, t
                        wv = 0.5 + 0.5 * noise(c, t * 1.0, 0.035, 0.7, 506 + me) + 0.22 * cos(75 * t + 6 * rnd(u, v, 504))
    return best, me, wv, tt
s    = staples()
r    = tile_random(s.id, seed=511).value
fine = fbm(freq=110, octaves=4, gain=0.85, seed=512)
wool = ramp(0.45 * s.t + 0.35 * s.wave + 0.2 * r, [(0.05, "#8a6f45"), (0.35, "#d0b98e"), (0.65, "#e9dec5"), (1, "#c5bcaa")])
col  = mix(wool, "#d5b167", grease * (1 - s.t).smoothstep(0.3, 1) * 0.6) * (0.7 + 0.3 * s.wave + 0.12 * fine)
material(relief=0.06, tile_size=0.12, base=surface(albedo=col, roughness=0.7, height=0.8 * s.height + 0.14 * s.wave))
