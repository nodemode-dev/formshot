# Hedgehog spines, 8 cm across: stiff cream spines with a brown band, crossing every way
band = 0.6         # darkness of the bands
@pixel(units=17, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 17, j % 17
                cx, cy = i + rnd(u, v, p * 31 + 613), j + rnd(u, v, p * 31 + 614)
                th = 0.9 + 2.4 * (rnd(u, v, p * 31 + 611) - 0.5) + 0.8 * noise(cx, cy, 6, 6, 612)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.9
                c = dy * cos(th) - dx * sin(th) - 0.15 * (2 * rnd(u, v, p * 31 + 616) - 1) * t * t
                w = 0.15 * (1 - t) ** 0.55
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 617) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 17 * v + 289 * p, t, c / w
    return best, me, tt, aa

s    = strands()
r    = tile_random(s.id, seed=621).value
t    = s.t + 0.14 * (r - 0.5)
dark = t.smoothstep(0.45, 0.6) * (0.92 - t).smoothstep(0, 0.1)
grow = fbm(freq=80, octaves=4, gain=0.8, seed=622)
col  = mix(mix("#c9b28a", "#f0e4c8", 0.6 * r + 0.4 * grow), "#4a3222", dark * band * 1.4)
skin = mix("#3a2d24", "#6b5644", grow)
on   = s.height.smoothstep(0.08, 0.2)
material(relief=0.09, tile_size=0.08, base=surface(albedo=mix(skin, col.clamp() * (0.7 + 0.3 * (1 - abs(s.a))), on), roughness=0.35 + 0.12 * grow + 0.3 * (1 - on), height=s.height))
