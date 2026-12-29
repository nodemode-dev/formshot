# Cratered moon, 1000 m across: overlapping impact craters with terraced walls and central peaks, young ones flinging bright rays
rays = 0.6         # brightness of the rays
@pixel(units=1, out="h ray fl")
def crat(x, y):
    h, ray, fl = 0, 0, 0
    for l, (n, big) in enumerate(((3, 0.44), (7, 0.42), (17, 0.42), (41, 0.4))):
        for j in range(-1, 2):
            for i in range(-1, 2):
                gx, gy = floor(x * n) + i, floor(y * n) + j
                a, b = gx % n, gy % n
                q = rnd(a, b, 11 + l)
                if q > 0.22:
                    dx, dy = x * n - gx - 0.5 - 0.7 * (rnd(a, b, 21 + l) - 0.5), y * n - gy - 0.5 - 0.7 * (rnd(a, b, 31 + l) - 0.5)
                    s = big * (0.35 + 0.65 * rnd(a, b, 41 + l))
                    r = hypot(dx, dy) / s
                    if r < 3.4:
                        r *= 1 + 0.06 * noise(x, y, 0.09 / n * 3, 0.09 / n * 3, 51)
                        age = 0.3 + 0.7 * rnd(a, b, 61 + l)
                        k = s / n * 7 * age
                        if r < 1.7:
                            z = -0.62 * smoothstep(r, 1.0, 0.62) + 0.34 * smoothstep(r, 1.6, 1.03) * smoothstep(r, 0.86, 1.03)
                            z += (0.07 * smoothstep(abs(r - 0.82), 0.06, 0.02) + 0.3 * smoothstep(r, 0.2, 0.02)) * (l < 2)
                            h += z * k
                            fl = max(fl, smoothstep(r, 0.6, 0.5) * (l < 2))
                        if l < 3 and q > 0.8:
                            th = noise(dx / (r * s + 0.01) * 0.2 + a / n, dy / (r * s + 0.01) * 0.2 + b / n, 0.035, 0.035, 71 + l)
                            ray = max(ray, smoothstep(th, -0.1, 0.6) * smoothstep(r, 3.4, 1) + smoothstep(r, 1.5, 0.8))
    return h, ray, fl
c    = crat()
soft = fbm(freq=3, octaves=6, gain=0.55, seed=81)
dust = fbm(freq=90, octaves=5, gain=0.92, seed=82)
grey = ramp(0.6 * soft + 0.4 * dust, [(0.3, "#6e6c6a"), (0.5, "#898683"), (0.7, "#a3a09b")])
grey = mix(mix(grey, "#6a6967", c.fl * 0.4), "#dddad3", (c.ray * rays * (0.6 + 0.6 * dust)).clamp() * 0.8)
material(relief=0.045, tile_size=1000, base=surface(albedo=grey, roughness=0.96, height=c.h + 0.12 * soft + 0.02 * dust))
