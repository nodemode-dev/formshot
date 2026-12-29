# Hopscotch parquet, 1.5 m across: large squares of boards and small dark squares turning round each other
vary = 0.5  # how much one piece differs from the next
sun  = 0.35  # bleached by the sun
@pixel(units=10, out="height id uv kind")
def lay(x, y):
    i, j = floor(x), floor(y)
    u, v = x - i, y - j
    k = (i - 2 * j) % 5
    if k == 2:
        return smoothstep(min(min(u, 1 - u), min(v, 1 - v)), 0.012, 0.05), 1 + i + 10 * j, (u, v), 1
    ox, oy = (k == 1) + (k == 4), (k == 3) + (k == 4)
    a, b = (u + ox) / 2, (v + oy) / 2
    e = min(min(a, 1 - a), min(b, 1 - b)) * 2
    ci, cj = (i - ox) % 10, (j - oy) % 10
    if rnd(ci, cj, 95) > 0.5:
        a, b = b, a
    n = floor(b * 4)
    f = b * 4 - n
    return smoothstep(min(e, min(f, 1 - f) / 2), 0.012, 0.05), 200 + n + 4 * (ci + 10 * cj), (a, f), 0
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    dx, dy = texel, texel
    if t.id(x + dx, y) != me:
        dx = -dx
    if t.id(x, y + dy) != me:
        dy = -dy
    p, q = t.uv(x + dx, y), t.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 5607 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5607) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5607))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5607))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5607) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5607) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5607) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 3 * (0.75 + 0.5 * rnd(me, 7, 5607)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5607) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5607), W * (0.1 + 0.8 * rnd(me, 16 + k, 5607)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5607))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=4345).value, tile_random(t.id, seed=1723).value
line = w.grain
body = ramp(line, [(0.0, "#672c1a"), (0.33, "#8b4528"), (0.67, "#a65d39"), (1.0, "#bb764f")])
body = mix(body, ramp(line, [(0.0, "#2a201b"), (0.33, "#3a2d25"), (0.67, "#4b3b30"), (1.0, "#5e4b3d")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
pale = fbm(freq=2, octaves=5, gain=0.55, seed=4259).smoothstep(0.35, 0.65) * sun
body = mix(body, mix("#b9a98f", "#d6cab4", line), pale * 0.7)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.15 * pale, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
