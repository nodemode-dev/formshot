# Bumblebee fur, 1.5 cm across: dense upright fuzz in lemon, black and white belts, tips lit up
fuzz = 0.6         # loose bright tips
@pixel(units=32, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(5):
            for f in range(5):
                i, j = floor(x) + g - 2, floor(y) + f - 2
                u, v = i % 32, j % 32
                cx, cy = i + rnd(u, v, p * 31 + 1863), j + rnd(u, v, p * 31 + 1864)
                th = 1.5708 + 1.7 * (rnd(u, v, p * 31 + 1861) - 0.5) + 0.7 * noise(cx, cy, 6, 6, 1862)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.3
                c = dy * cos(th) - dx * sin(th) - 0.5 * (2 * rnd(u, v, p * 31 + 1866) - 1) * t * t
                w = 0.13 * (1 - t) ** 0.6
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 1867) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 32 * v + 1024 * p, t, c / w
    return best, me, tt, aa

k    = strands()
r    = tile_random(k.id, seed=1871).value
@pixel(units=1, out="zone")
def belts(x, y, t=k.t, r=r):
    v = y - 0.05 * t + 0.05 * (r - 0.5) + 0.03 * noise(x, y, 0.3, 0.3, 1872) + 0.05
    return v - floor(v)
z    = belts()
hue  = ramp(z, [(0, "#29262a"), (0.24, "#e3b02a"), (0.45, "#29262a"), (0.72, "#ebe6da"), (0.88, "#29262a")], interpolation="constant")
col  = hue * (0.62 + 0.35 * r + 0.25 * k.t) + (0.05 * fuzz) * k.t.smoothstep(0.5, 1) * mix("#8a8178", "#f0e6c8", r)
on   = k.height.smoothstep(0.05, 0.25)
material(relief=0.07, tile_size=0.015, base=surface(albedo=mix(hue * 0.45 + 0.012, col, on), roughness=0.75, height=k.height))
