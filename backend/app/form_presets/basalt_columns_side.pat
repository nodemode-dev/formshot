# Basalt columns, side view, 4 m across: tall upright prisms with flat facets, cross joints at odd heights and chisel marks between them
@pixel(units=10, out="h id joint face")
def prism(x, y):
    X = x + 0.05 * noise(x, y, 2, 5, 31)
    n = floor(X)
    f = X - n
    lo = 0.45 * (rnd(n % 10, 1, 32) - 0.5)
    if f < lo:
        n -= 1
        f += 1
        lo = 0.45 * (rnd(n % 10, 1, 32) - 0.5)
    hi = 1 + 0.45 * (rnd((n + 1) % 10, 1, 32) - 0.5)
    if f > hi:
        n += 1
        f -= 1
        lo = hi - 1
        hi = 1 + 0.45 * (rnd((n + 1) % 10, 1, 32) - 0.5)
    m = n % 10
    w = hi - lo
    s = (f - lo) / w
    a, b = 0.18 + 0.2 * rnd(m, 2, 33), 0.62 + 0.2 * rnd(m, 3, 33)
    h = s / a if s < a else ((1 - s) / (1 - b) if s > b else 1)
    fc = 0 if s < a else (2 if s > b else 1)
    p = y / 10 * (3 + floor(3 * rnd(m, 4, 33))) + rnd(m, 5, 33) + 0.03 * noise(x, y, 0.8, 0.8, 34)
    k = floor(p)
    g = abs(p - round(p))
    q = rnd(m, k % floor(3 + floor(3 * rnd(m, 4, 33))), 35)
    return h ** 0.8 * w * 0.6 + 0.24 * rnd(m, 6, 33) + 0.12 * q, 1 + m * 8 + k % floor(3 + floor(3 * rnd(m, 4, 33))), smoothstep(g, 0.018, 0.004), fc
p    = prism()
rough_ = 0.5       # broken edges and marks
mark = aniso_noise(scale=(9, 60), octaves=4, gain=0.6, seed=37)
b_   = broken_plates(size=0.1, smallest=0.01, stretch=2, amount=0.3, small=0.6, seed=38)
d    = fine_detail(id=p.id, size=0.03, specks=0.4, pits=0.4, cracks=0.4, seed=39)
deep = p.h.smoothstep(0.32, 0.08)
st   = palette(id=p.id, colors=[(0, "#54585c"), (0.5, "#666a6c"), (0.8, "#7c746a"), (1, "#474a4e")], size=0.12, seed=40) * (0.5 + 0.85 * d.tone + 0.15 * mark)
st   = mix(st, "#a5764a", (fbm(freq=5, octaves=8, gain=0.68, seed=41) - 0.62).smoothstep(0, 0.1) * 0.5)
st   = mix(st, "#27282b", max(deep * 0.7, p.joint * 0.8))
material(relief=0.1, tile_size=4, base=surface(albedo=st, roughness=0.88, height=p.h - 0.16 * p.joint + rough_ * (0.07 * b_.height + 0.035 * mark) + 0.04 * d.height))
