# Frost on a window, 30 cm across: feathered ferns of ice curling across blue glass, clear gaps, sparkling tips
@pixel(units=5, out="ice")
def ferns(x, y):
    best = 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 5) % 5, (j + 5) % 5
            px, py = x - i - rnd(u, v, 1), y - j - rnd(u, v, 2)
            an = 6.2832 * rnd(u, v, 3)
            a, b = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            b -= 0.22 * (rnd(u, v, 4) - 0.5) * a * a * 2
            ln = 1.0 + 0.9 * rnd(u, v, 5)
            t = a / ln
            if t > 0 and t < 1:
                wd = 0.42 * (1 - t) ** 0.8 * smoothstep(t, 0, 0.1)
                c = abs(b)
                stem = smoothstep(c, 0.022, 0.004)
                w = (a - 0.75 * c) * 11
                f = abs(w - floor(w) - 0.5)
                barb = smoothstep(f, 0.2, 0.05) * smoothstep(c, wd, wd * 0.75)
                z = (c - 0.75 * a) * 40
                g = abs(z - floor(z) - 0.5)
                tooth = smoothstep(g, 0.3, 0.1) * smoothstep(f, 0.42, 0.25) * smoothstep(c, wd, wd * 0.7) * 0.6
                best = max(best, max(stem, max(barb, tooth)) * (1 - 0.35 * t))
    return best
frost = 0.6        # how thick the frost is
f    = ferns()
fine = fbm(freq=90, octaves=5, gain=0.9, seed=2)
haze = fbm(freq=6, octaves=7, gain=0.63, seed=3)
ice  = (f * (0.6 + 0.6 * fine) + 0.5 * haze.smoothstep(0.62 - 0.2 * frost, 0.85) * fine).clamp()
col  = mix(mix("#2f4a5e", "#48687d", haze), "#e8f2f6", ice.smoothstep(0.05, 0.75))
material(relief=0.008, tile_size=0.3, base=surface(albedo=col, roughness=0.08 + 0.55 * ice, height=0.2 + 0.7 * ice))
