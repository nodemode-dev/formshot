# Terracotta baguettes, 1.8 m across: square fired-clay tubes hung level in front of a dark wall, some close and some far apart, on slim steel rails
dust = 0.25        # dust
shades = 0.6       # how much the tubes differ
tubes = [(0.0, 0.62), (0.80, 0.62), (1.60, 1.0), (2.95, 0.62), (3.95, 0.62), (4.75, 0.62), (5.55, 1.0), (6.80, 0.62), (7.95, 0.62), (8.75, 1.0), (10.0, 0.62), (11.1, 0.62)]
@pixel(units=12, out="h1 id g rail")
def lay(x, y):
    x, y = (x + 2) % 12, (y + 9.2) % 12
    for i, (t, w1) in enumerate(tubes):
        a = y - t
        if a >= 0 and a < w1:
            s = floor((x + 5 * (i % 2)) / 6) % 2
            e = min(a, w1 - a)
            j = (x + 5 * (i % 2)) % 6
            k = min(j, 6 - j)
            gr = smoothstep(abs(a - w1 / 2), 0.05, 0.03) * (w1 > 0.8)
            return (0.72 + 0.12 * (w1 > 0.8) + 0.10 * smoothstep(e, 0.0, 0.07) - 0.10 * gr) * smoothstep(k, 0.02, 0.05), 1 + i + 20 * s, 0, 0
    r = abs(x - 3 - 6 * floor(x / 6))
    if r < 0.16:
        return 0.42, 90, 1, 1
    return 0, 91, 1, 0
w    = lay()
own  = tile_random(w.id, seed=1691).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1692)
ext  = aniso_noise(scale=(5, 300), octaves=3, gain=0.7, seed=1693)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1694)
clay = mix("#b8694a", ramp(own, ["#a5583c", "#c67e58", "#b5694a", "#d29a74"]), shades) * (0.55 + 0.3 * ext + 0.6 * d.tone)
clay = mix(clay, "#c9b8a3", 0.6 * dust * soft.smoothstep(0.42, 0.75))
back = mix("#2c2b2a", "#8c8f91", w.rail)
wall = mix(clay, back, w.g)
material(relief=0.045, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.88, 0.6, w.g), height=w.h1 + 0.02 * ext * (1 - w.g)))
