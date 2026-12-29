# Spider web with dew, 40 cm across: spokes and sagging spiral strung with bright drops over dark leaves
drops = 0.7        # size of the dew drops
@pixel(units=1, out="silk drop shine")
def orb(x, y):
    dx, dy = x - 0.5, y - 0.5
    d = hypot(dx, dy)
    th = atan2(dy, dx)
    n = 16
    s = (th / 6.2832 + 0.5) * n
    k = floor(s) % n
    f = s - floor(s) - 0.5
    spoke = abs(abs(f) - 0.5) / n * 6.2832 * d
    rr = d + 0.035 * (0.25 - f * f) * 4 * d
    q = rr * 17 + 0.12 * cos(4 * th)
    j = floor(q)
    g = abs(q - j - 0.5) / 17
    on = (j > 1)
    silk = max(smoothstep(spoke, 0.003, 0.0014), smoothstep(g, 0.0027, 0.0012) * on)
    best, sh = 0, 0
    c = (f + 0.5) * max(floor(j * 0.9), 1)
    b = c - floor(c) - 0.5
    a = b / max(floor(j * 0.9), 1) / n * 6.2832 * (j + 0.5) / 17
    r = (0.005 + 0.009 * rnd(j + 40 * k, floor(c), 2021)) * (0.4 + 0.9 * drops) * (rnd(j + 40 * k, floor(c), 2022) > 0.12) * on
    at = ((k + (floor(c) + 0.5) / max(floor(j * 0.9), 1)) / n - 0.5) * 6.2832
    r = r * (max(abs(cos(at)), abs(sin(at))) * (j + 0.5) / 17 < 0.482) + 0.00001
    e = hypot(a, q / 17 - (j + 0.5) / 17)
    if e < r:
        best = sqrt(1 - (e / r) ** 2)
        sh = smoothstep(hypot(a + 0.3 * r, (q - j - 0.5) / 17 + 0.35 * r), 0.35 * r, 0.1 * r)
    return silk, best, sh
w    = orb()
leaf = scatter(count=150, shape="leaf", size=0.13, scale=(0.5, 1), aspect=0.45, value=(0.1, 1), seed=2031)
r    = tile_random(leaf.id, seed=2032).value
fine = fbm(freq=60, octaves=5, gain=0.75, seed=2033)
back = mix("#26301f", "#4a5f38", 0.5 * r + 0.3 * fine + 0.3 * leaf.height)
drop = w.drop.smoothstep(0, 0.3)
col  = mix(back, "#c4cac6", w.silk * 0.85)
col  = mix(col, mix("#8fa39a", "#eef0ee", w.shine), drop)
material(relief=0.02, tile_size=0.4, base=surface(albedo=col, roughness=mix(0.7, 0.06, drop), height=0.3 * leaf.height + 0.35 * w.silk + 0.12 * drop + 0.25 * w.drop))
