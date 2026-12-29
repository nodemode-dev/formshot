# Guinea pig rosettes, 25 cm across: hair that whirls out from several crowns and meets in standing ridges, ginger, white and black
patchy = 0.5       # how much white between the colours
@pixel(units=30, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 30, j % 30
                cx, cy = i + rnd(u, v, p * 31 + 591), j + rnd(u, v, p * 31 + 592)
                near, wx, wy = 99, 0, 0
                for h in range(4):
                    ox, oy = cx - 7.5 - 15 * (h % 2) - 5 * floor(h / 2), cy - 7.5 - 15 * floor(h / 2)
                    ox, oy = ox - 30 * round(ox / 30), oy - 30 * round(oy / 30)
                    if hypot(ox, oy) < near:
                        near, wx, wy = hypot(ox, oy), ox, oy
                near = atan2(wy, wx) + 0.5 + 0.3 * (rnd(u, v, p + 592) - 0.5)
                th = near
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 3.0
                c = dy * cos(th) - dx * sin(th) - 0.5 * (2 * rnd(u, v, p * 31 + 594) - 1) * t * t
                w = 0.17 * (1 - t) ** 0.5
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 595) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 30 * v + 900 * p, t, c / w
    return best, me, tt, aa

k    = strands()
r    = tile_random(k.id, seed=601).value
z1   = fbm(freq=2, octaves=4, gain=0.5, seed=602) + 0.06 * (r - 0.5)
z2   = fbm(freq=2, octaves=4, gain=0.5, seed=603) + 0.06 * (r - 0.5)
gin  = mix("#a85f28", "#dda05e", 0.6 * r + 0.4 * k.t)
col  = mix(gin, mix("#2a2625", "#5b5049", 0.6 * r + 0.3 * k.t), (z1 - 0.52).smoothstep(0, 0.03))
col  = mix(col, mix("#cfc4b2", "#f0eadf", r), (z2 - 0.62 + 0.2 * patchy).smoothstep(0, 0.03))
on   = k.height.smoothstep(0.05, 0.2)
material(relief=0.03, tile_size=0.25, base=surface(albedo=mix(col * 0.4, col * (0.75 + 0.3 * (1 - abs(k.a))), on), roughness=0.62, height=k.height))
