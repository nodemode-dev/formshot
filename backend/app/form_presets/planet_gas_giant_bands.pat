# Gas giant bands, 1000 m across: cream, ochre and rust cloud belts sheared into festoons, plumes and chains of small white ovals
@pixel(units=8, out="v e id")
def gas(x, y):
    X, Y, eye = x, y, 0
    for k, (n, m, sz) in enumerate(((5, 1.1, 0.5), (8, 2.6, 0.34), (4, 4.3, 0.6), (9, 5.7, 0.3), (6, 7.0, 0.42))):
        for i in range(-1, 2):
            gx = floor(x * n / 8) + i
            a = gx % n
            cx, cy = (gx + 0.5 + 0.5 * (rnd(a, k, 211) - 0.5)) * 8 / n, m + 0.2 * (rnd(a, k, 212) - 0.5)
            dx, dy = x - cx, y - cy
            dy -= 8 * round(dy / 8)
            s = sz * (0.6 + 0.6 * rnd(a, k, 213))
            r = hypot(dx / 1.7, dy) / s
            if r < 1:
                t = (5 if k % 2 == 0 else -5) * (1 - r) ** 2
                ux, uy = dx / 1.7, dy
                X += (ux * cos(t) - uy * sin(t) - ux) * 1.7
                Y += uy * cos(t) + ux * sin(t) - uy
                eye = max(eye, smoothstep(r, 0.55, 0.2) * smoothstep(rnd(a, k, 214), 0.45, 0.5))
    Y += 0.3 * noise(X, Y, 1.4, 0.45, 215) + 0.12 * noise(X, Y, 0.5, 0.2, 216) + 0.05 * noise(X, Y, 0.18, 0.09, 217)
    v = noise(0.5, Y, 8, 0.75, 218) + 0.5 * noise(0.5, Y, 8, 0.28, 219) + 0.25 * noise(0.5, Y, 8, 0.1, 220)
    f = fbm(X, Y, 1.6, 0.16, 221, 5, 0.6)
    return 0.5 + 0.5 * v + 0.13 * f, eye, 0

storm = 0.6        # strength of the small white ovals
g    = gas()
fine = warp(aniso_noise(scale=(14, 120), octaves=4, gain=0.6, seed=222), amount=0.02, freq=9, octaves=3, seed=223)
col  = ramp(g.v + 0.06 * (fine - 0.5), [(0.08, "#8a5238"), (0.24, "#b87848"), (0.36, "#d9b48a"), (0.46, "#efe2c8"), (0.55, "#d3b490"), (0.64, "#a9694a"), (0.74, "#c99a6c"), (0.86, "#ece0cc"), (1, "#9aa3ab")])
col  = mix(col, "#efe9dc", g.e * storm)
material(relief=0.006, tile_size=1000, base=surface(albedo=col, roughness=0.75, height=0.6 * g.v + 0.15 * fine + 0.2 * g.e))
