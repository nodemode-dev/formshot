# Badger hair, 12 cm across: bristly single hairs, each one white, then black, then white at the tip
band = 0.5         # length of the black band
@pixel(units=34, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 34, j % 34
                cx, cy = i + rnd(u, v, p * 31 + 171), j + rnd(u, v, p * 31 + 172)
                th = 1.5708 + 0.55 * (rnd(u, v, p * 31 + 175) - 0.5) + 0.5 * noise(cx, cy, 11, 11, 176)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.9
                c = dy * cos(th) - dx * sin(th) - 0.5 * (2 * rnd(u, v, p * 31 + 174) - 1) * t * t
                w = 0.11 * (1 - t) ** 0.45
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 175) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 34 * v + 1156 * p, t, c / w
    return best, me, tt, aa

b    = strands()
j    = tile_random(b.id, seed=181).value
t    = b.t + 0.16 * (j - 0.5)
blk  = (t - 0.36 + 0.14 * band).smoothstep(0, 0.05) * (0.62 + 0.22 * band - t).smoothstep(0, 0.05)
root = mix("#a89c86", "#e9e3d6", b.t.smoothstep(0, 0.4))
col  = mix(root, "#2b2928", blk) * (0.7 + 0.3 * (1 - abs(b.a)))
under = mix("#5d5348", "#93877a", fbm(freq=60, octaves=4, gain=0.8, seed=182))
on   = b.height.smoothstep(0.05, 0.15)
material(relief=0.04, tile_size=0.12, base=surface(albedo=mix(under, col, on), roughness=0.55 + 0.1 * j, height=b.height))
