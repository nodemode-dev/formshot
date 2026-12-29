# Dripping gloss paint, 50 cm across: coat after coat of glossy colour poured over an edge, long drips with fat beads at the end, white below
@pixel(units=16, out="height layer edge")
def form(x, y):
    y = (y + 14.5) % 16
    top, la, ed = 0, 0, 0
    for k in range(4):
        n = 16
        base = 4 * k
        for m in range(3):
            i = floor(x + 0.37 * k) + m - 1
            c = (i + 16) % 16 + 20 * k
            cx = i + 0.5 - 0.37 * k + 0.35 * (rnd(c, 1, 32) - 0.5)
            L = 1.2 + 6.5 * rnd(c, 2, 39) ** 2
            w = 0.24 + 0.2 * rnd(c, 3, 46)
            v = (y - base + 16) % 16
            d = abs(x - cx)
            ww = w * (1.0 + 0.9 * smoothstep(v, 1.0, 0.1)) + 0.22 * smoothstep(v, 0.6, 0)
            e = ww - d
            b = w * 1.25 - hypot(d, (v - L) * 0.8)
            if v > L:
                e = b
            else:
                e = max(e, b)
            if e > 0 and v < L + 1:
                z = 0.2 * (k + 1) * 0 + 0.3 + 0.5 * sqrt(clamp(e / w, 0, 1)) * (0.45 + 0.55 * smoothstep(v, L - 2, L))
                if v < 15 and (la == 0 or v < 16 * 0.25 or z > top):
                    top, la, ed = z, k + 1, e
    return top, la, ed
m    = form()
gloss = 0.8        # wetness of the gloss
soft = fbm(freq=5, octaves=5, gain=0.5, seed=53)
fine = fine_detail(size=0.03, specks=0.2, pits=0.1, seed=60)
who  = m.layer / 4
col  = ramp(who - 0.01, [(0, "#ddd9cf"), (0.13, "#d64b3a"), (0.38, "#e8a93a"), (0.63, "#2f7f8f"), (0.87, "#e7dcc6")], interpolation="constant")
material(relief=0.02, tile_size=0.5, base=surface(albedo=mix(col * (0.92 + 0.1 * soft), "#f0eee8", 0.04 * fine.tone), metallic=0, roughness=0.42 - 0.36 * gloss * m.layer.clamp() + 0.05 * fine.tone, height=m.height + 0.02 * soft + 0.006 * fine.height))
