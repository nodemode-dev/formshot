# Faceted wall panel, 1.8 m across: three-sided pyramids with their points pulled off centre, some high and some flat, sharp cut facets, dove grey concrete
relief_depth = 0.6 # how deep the relief is
dust = 0.3         # dust in the hollows
@pixel(units=6, out="h1 id e")
def lay(x, y):
    x, y = (x + 0.3) % 6, (y + 0.4) % 6
    u, v = x + 0.5 * y, y
    i, j = floor(u), floor(v)
    a, b = u - i, v - j
    t = a + b > 1
    h00 = rnd((i + 3 * floor(j / 6) + 42) % 6, j % 6, 3)
    h10 = rnd((i + 1 + 3 * floor(j / 6) + 42) % 6, j % 6, 3)
    h01 = rnd((i + 3 * floor((j + 1) / 6) + 42) % 6, (j + 1) % 6, 3)
    h11 = rnd((i + 1 + 3 * floor((j + 1) / 6) + 42) % 6, (j + 1) % 6, 3)
    p, q, r = a, b, 1 - a - b
    s = h00
    if t:
        p, q, r, s = 1 - a, 1 - b, a + b - 1, h11
    c1, c2 = 0.2 + 0.27 * h01, 0.2 + 0.27 * h10
    e = min(min(p, q), r)
    h = min(min(p / c1, q / c2), r / (1 - c1 - c2)) * (0.35 + 0.65 * s)
    return h, 1 + t + 2 * ((i + 3 * 0 + 42) % 6) + 12 * j, e + 0.008
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=1041)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=1042)
own  = tile_random(w.id, seed=1043).value
seam = w.e.smoothstep(0.012, 0.004)
wall = mix("#9a9b9c", "#b3b3b1", 0.5 * soft + 0.5 * w.h1) * (0.7 + 0.6 * d.tone) * (0.94 + 0.12 * own)
low  = 1 - cavity(w.h1, radius=0.02, strength=5)
wall = mix(wall, "#6f6d69", (dust * (0.6 * low + 0.7 * soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
wall = mix(wall, "#4c4841", 0.75 * seam)
material(relief=0.06, tile_size=1.8, base=surface(albedo=wall, roughness=0.85, height=(0.25 + 0.75 * relief_depth) * w.h1 - 0.12 * seam + 0.02 * d.height))
