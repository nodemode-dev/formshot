# Deep field of galaxies, 1000 m across: hundreds of tiny spirals, tilted discs and golden ellipses floating in the dark at every distance
@pixel(units=1, out="lum hue")
def field(x, y):
    lum, hu = 0, 0.5
    for l, n in enumerate((4, 9, 21)):
        for j in range(-1, 2):
            for i in range(-1, 2):
                gx, gy = floor(x * n) + i, floor(y * n) + j
                a, b = gx % n, gy % n
                q, w = rnd(a, b, 541 + l), rnd(a, b, 551 + l)
                dx, dy = x * n - gx - 0.5 - 0.8 * (rnd(a, b, 561 + l) - 0.5), y * n - gy - 0.5 - 0.8 * (rnd(a, b, 571 + l) - 0.5)
                t = 6.283 * rnd(a, b, 581 + l)
                u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
                tilt = 0.2 + 0.8 * rnd(a, b, 591 + l)
                s = (0.16 + 0.34 * q) * (0.75 if l == 2 else 1)
                r = hypot(u, v / tilt) / s
                if r < 1 and w > 0.2:
                    core = exp(-r * r * 40) + 0.35 * exp(-r * 5)
                    if w > 0.48:
                        th = atan2(v / tilt, u) + 3.6 * log(r + 0.06)
                        arm = (0.5 + 0.5 * cos(2 * th + 1.5 * noise(x, y, 0.12 / n, 0.12 / n, 600))) ** 2
                        z = core * 0.8 + 0.75 * arm * smoothstep(r, 1, 0.2) * (0.6 + 0.6 * noise(x, y, 0.05 / n, 0.05 / n, 601)) * smoothstep(r, 0, 0.15)
                        c = 0.75 - 0.55 * exp(-r * r * 14)
                    else:
                        z = core + 0.45 * smoothstep(r, 0.8, 0) ** 2
                        c = 0.12 + 0.2 * q
                    z *= 0.4 + 0.6 * rnd(a, b, 611 + l)
                    if z > lum:
                        lum, hu = z, c
    return lum, hu
bright = 0.6       # brightness of the galaxies
g    = field()
s    = scatter(count=1200, size=0.0016, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.1, 0.8), seed=621).height
fine = fbm(freq=100, octaves=4, gain=0.9, seed=622)
hue  = ramp(g.hue, [(0.1, "#ffb070"), (0.35, "#ffe0b8"), (0.55, "#d8e4ff"), (0.8, "#7aa8ff")])
em   = hue * g.lum.clamp() * (0.6 + 2 * bright) + mix("#000000", "#ffffff", s * s) + "#020309"
material(relief=0.004, tile_size=1000, base=surface(albedo=mix("#202126", hue, g.lum.clamp() * 0.8) * (0.95 + 0.1 * fine), roughness=0.72 + 0.3 * fine, height=0.5 * g.lum + 0.1 * s + 0.15 * fine, emissive=em))
