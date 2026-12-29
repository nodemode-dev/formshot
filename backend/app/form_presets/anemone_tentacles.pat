# Sea anemone, 15 cm across: crowded waving fingers, olive and cream with bulbs of magenta at the ends
bulbs = 0.7        # colour of the tips
@pixel(units=11, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 11, j % 11
                cx, cy = i + rnd(u, v, p * 31 + 2173), j + rnd(u, v, p * 31 + 2174)
                th = 6.2832 * noise(cx, cy, 5.5, 5.5, 2171) + 1.6 * (rnd(u, v, p * 31 + 2172) - 0.5)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.4
                c = dy * cos(th) - dx * sin(th) - 0.9 * (2 * rnd(u, v, p * 31 + 2176) - 1) * t * t
                w = 0.27 * (1 - t) ** 0.16
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 2177) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 11 * v + 121 * p, t, c / w
    return best, me, tt, aa

t    = strands()
r    = tile_random(t.id, seed=2181).value
fine = fbm(freq=60, octaves=4, gain=0.7, seed=2182)
tip  = t.t.smoothstep(0.76, 0.86)
ring = (0.03 - abs(t.t - 0.72)).smoothstep(0, 0.02)
body = ramp(0.6 * t.t + 0.25 * r + 0.2 * fine, [(0.05, "#5a5a34"), (0.4, "#9a9a5e"), (0.75, "#d6cfa4")])
col  = mix(mix(body, "#efe9d2", ring), mix("#b02f7a", "#e07ab8", 0.6 * r + 0.3 * fine), tip * bulbs)
on   = t.height.smoothstep(0.05, 0.25)
round_ = (1 - t.a * t.a).clamp().pow(0.5)
col  = mix("#3b3a28", col * (0.5 + 0.55 * t.height), on)
material(relief=0.11, tile_size=0.15, base=surface(albedo=col, roughness=0.26 + 0.12 * fine, height=t.height + 0.08 * round_ + 0.06 * tip * round_))
