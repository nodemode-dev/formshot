# Carved cinnabar lacquer, 16 cm across: a hundred coats of red cut into peonies and leaves over a fine key-pattern ground, soft shoulders, dark depths
@pixel(units=3, out="height petal")
def form(x, y):
    a, b = fract(x * 7), fract(y * 7)
    u, v = a - 0.5, b - 0.5
    d = min(abs(max(abs(u), abs(v)) - 0.34), max(abs(u) - 0.16, abs(v)))
    z, p = 0.12 * smoothstep(d, 0.09, 0.03), 0
    for k in range(3):
        for n in range(3):
            i, j = floor(x) + n - 1, floor(y) + k - 1
            c = (i + 3) % 3 + 3 * ((j + 3) % 3)
            dx, dy = x - i - 0.5 - 0.18 * (rnd(c, 1, 511) - 0.5), y - j - 0.5 - 0.18 * (rnd(c, 2, 518) - 0.5)
            r, t = hypot(dx, dy), atan2(dy, dx) / 6.2832 + rnd(c, 3, 525)
            for l in range(3):
                R = 0.4 * (1 - 0.28 * l)
                f = (fract(t * (6 - l) + 0.5 * l) - 0.5) * 2
                lobe = 0.8 + 0.2 * sqrt(1 - f * f) + 0.03 * cos(f * 14)
                e = R * lobe * (1 - 0.18 * smoothstep(abs(f), 0.8, 1)) - r
                if e > 0:
                    w = 0.38 + 0.17 * l + 0.14 * smoothstep(e, 0, 0.03) - 0.1 * smoothstep(e, 0.03, 0.16) - 0.05 * smoothstep(abs(fract(f * 4) - 0.5), 0.12, 0.02) * smoothstep(e, 0.03, 0.06)
                    z, p = max(z, w), 1
            if r < 0.06:
                z = 0.92 + 0.08 * cos(r * 160)
            for l in range(3):
                g = 6.2832 * (l / 3 + rnd(c, 4, 532))
                px, py = dx - 0.5 * cos(g), dy - 0.5 * sin(g)
                uu, vv = px * cos(g) + py * sin(g), py * cos(g) - px * sin(g)
                w = 0.1 * (1 - (uu / 0.2) ** 2) * (1 + 0.2 * cos(uu * 70))
                if abs(uu) < 0.2 and abs(vv) < w and r > 0.36:
                    z, p = max(z, 0.32 + 0.12 * smoothstep(w - abs(vv), 0, 0.03) - 0.09 * smoothstep(abs(vv), 0.012, 0.003) - 0.05 * smoothstep(abs(fract((uu - abs(vv)) * 14) - 0.5), 0.15, 0.03)), 1
    return z, p
m    = form()
depth = 0.6        # shade in the cuts
h    = m.height.blur(0.0016)
low  = 1 - cavity(h, radius=0.01, strength=7)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=539)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=546)
material(relief=0.045, tile_size=0.16, base=surface(albedo=mix(mix("#a82c20", "#cb4630", 0.5 * soft + 0.5 * h), "#551813", (low * (0.4 + depth)).clamp()), metallic=0 * m.petal, roughness=0.24 + 0.1 * fine + 0.2 * low, height=h + 0.006 * fine))
