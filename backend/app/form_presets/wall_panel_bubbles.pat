# Bubble relief wall panel, 1.2 m across: smooth hollows and domes of many sizes pressed into plaster like foam, warm white
relief_depth = 0.6 # how deep the relief is
dust = 0.3         # dust in the hollows
@pixel(units=6, out="h1 id e")
def lay(x, y):
    best, me = -9, 0
    for k in range(9):
        i, j = floor(x) + k % 3 - 1, floor(y) + floor(k / 3) - 1
        ii, jj = (i + 6) % 6, (j + 6) % 6
        r = 0.34 + 0.30 * rnd(ii, jj, 1)
        q = 1 - hypot(x - i - 0.5 - 0.5 * (rnd(ii, jj, 2) - 0.5), y - j - 0.5 - 0.5 * (rnd(ii, jj, 3) - 0.5)) / r
        if q > best:
            best, me = q, 1 + ii + 6 * jj
    s = sqrt(max(1 - (1 - max(best, 0)) ** 2, 0))
    up = rnd(me, 1, 4) < 0.55
    return 0.45 + (0.5 * s if up else -0.42 * s), me, 1
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=1051)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=1052)
own  = tile_random(w.id, seed=1053).value
seam = w.e.smoothstep(0.012, 0.004)
wall = mix("#d6cebf", "#eae3d6", 0.5 * soft + 0.5 * w.h1) * (0.7 + 0.6 * d.tone) * (0.94 + 0.12 * own)
low  = 1 - cavity(w.h1, radius=0.02, strength=5)
wall = mix(wall, "#a2937c", (dust * (0.6 * low + 0.7 * soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
wall = mix(wall, "#4c4841", 0.75 * seam)
material(relief=0.1, tile_size=1.2, base=surface(albedo=wall, roughness=0.55, height=(0.25 + 0.75 * relief_depth) * w.h1 - 0.12 * seam + 0.02 * d.height))
