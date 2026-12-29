# Millefiori glass, 6 cm across: a thousand flowers, slices of patterned rods fused side by side, stars, rings and petals in bright glass
melt = 0.4         # how far the canes ran together
gloss = 0.5        # how glossy it is
vary = 0.4         # difference in tone from piece to piece
@helper
def hexa(x, y, n, m):
    best, hu, hv, hx, hy = 9, 0, 0, 0, 0
    for k in range(3):
        j = floor(y * m) + k - 1
        s = x * n - 0.5 * (j % 2)
        px, py = s - floor(s) - 0.5, (y * m - j - 0.5) * 0.866
        if hypot(px, py) < best:
            best, hu, hv, hx, hy = hypot(px, py), floor(s) % n, j % m, px, py
    return 0.5 - max(abs(hx), abs(hx) * 0.5 + abs(hy) * 0.866), hx, hy, hu, hv
@pixel(units=1, out="layer id edge wob")
def canes(x, y):
    x2 = x + 0.012 * noise(x, y, 0.12, 0.12, 301) + 0.006 * melt * noise(x, y, 0.04, 0.04, 309)
    y2 = y + 0.012 * noise(x, y, 0.12, 0.12, 320) + 0.006 * melt * noise(x, y, 0.04, 0.04, 327)
    e, hx, hy, u, v = hexa(x2, y2, 9, 10)
    d, an = hypot(hx, hy), atan2(hy, hx) + 6 * rnd(u, v, 336)
    n = 5 + floor(4 * rnd(u, v, 344))
    k = rnd(u, v, 355)
    s = 1 + 0.32 * cos(an * n) if k < 0.45 else 1 + 0.24 * abs(cos(an * n * 0.5)) - 0.1 if k < 0.75 else 1.0
    l = d * 2 / s
    q = 0
    if l > 0.2:
        q = 1
    if l > 0.42:
        q = 2
    if l > 0.66:
        q = 3
    if l > 0.82:
        q = 4
    return q, 1 + u + 9 * v, e, 0
p    = canes()
ra, rb, rc = tile_random(p.id, seed=362).value, tile_random(p.id, seed=371).value, tile_random(p.id, seed=379).value
set_ = [(0, "#d92f3a"), (0.17, "#f0eadb"), (0.34, "#1f4fa8"), (0.5, "#f0c22f"), (0.66, "#2c9c8c"), (0.82, "#e8772e"), (0.92, "#6c3a92")]
c0   = ramp(ra, set_, interpolation="constant")
c1   = ramp(rb, set_, interpolation="constant")
c2   = ramp(rc, set_, interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=390)
col  = mix(mix(mix(mix(c0, c1, (p.layer - 0.5).clamp()), "#f0ece0", (p.layer - 1.5).clamp()), c2, (p.layer - 2.5).clamp()), c1 * 0.7, (p.layer - 3.5).clamp())
material(relief=0.004, tile_size=0.06, base=surface(albedo=(mix(col, "#22315a", p.edge.smoothstep(0.03, 0.0) * 0.7) * (0.9 + 0.14 * soft)) * (1 - 0.4 * vary * tile_random(p.id, seed=397).value),
    roughness=((0.06 + 0.05 * soft) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.3 * p.edge.smoothstep(0, 0.25) + 0.2 * soft))
