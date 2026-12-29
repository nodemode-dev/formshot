# Ladder mud cracks, 1.2 m across: long parallel cracks with short cross cracks, brick-like slabs of silt along a drying shore, warped edges
open_ = 0.5        # width of the cracks
@pixel(units=12, out="edge id side")
def slab(x, y):
    Y = y + 0.35 * noise(x, y, 4, 4, 131) + 0.09 * fbm(x, y, 0.8, 0.8, 132, 4)
    X = x + 0.3 * noise(x, y, 3, 3, 133) + 0.09 * fbm(x, y, 0.8, 0.8, 134, 4)
    r = floor(Y)
    f = Y - r
    m = r % 12
    lo, hi = 0.16 * (rnd(m, 1, 135) - 0.5), 1 + 0.16 * (rnd((m + 1) % 12, 1, 135) - 0.5)
    e = min(f - lo, hi - f)
    n = 5 + floor(3 * rnd(m, 2, 136))
    c = (X / 12 + rnd(m, 3, 137)) * n
    k = floor(c)
    g = c - k
    jl, jr = 0.4 * (rnd(k % n, m, 138) - 0.5), 1 + 0.4 * (rnd((k + 1) % n, m, 138) - 0.5)
    s = min(g - jl, jr - g) * 12 / n
    e2 = min(e, s) if s > 0 and e > 0 else 0
    return e2, 1 + m * 16 + k % n, g
s    = slab()
r, q = tile_random(s.id, seed=139).value, tile_random(s.id, seed=140).value
fin  = fractures(mode="network", scale=13, width=0.0022, wiggle=0.4, branches=0.5, seed=141).depth
gap  = s.edge.smoothstep(0.03 + 0.07 * open_, 0.01)
curl = (0.32 - s.edge).smoothstep(0, 0.32).pow(2)
d    = fine_detail(id=s.id, size=0.025, specks=0.3, pits=0.3, seed=142)
clay = palette(id=s.id, colors=[(0, "#9c8f7d"), (0.5, "#ada08d"), (0.8, "#8c7d6b"), (1, "#bdb19d")], size=0.15, seed=143) * (0.52 + 0.85 * d.tone + 0.15 * r)
col  = mix(mix(clay, "#5d5042", fin * 0.6), "#3b3027", gap)
material(relief=0.04, tile_size=1.2, base=surface(albedo=col, roughness=0.92, height=(0.5 + 0.12 * r + 0.3 * curl * (0.4 + q) - 0.12 * fin) * (1 - gap) + 0.05 * d.height))
