# Fan marquetry, 50 cm across: sand-shaded shells of satinwood set in ovals on dark mahogany, the edges of every rib scorched
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=2, out="height id uv kind shade")
def lay(x, y):
    q = floor(y)
    s = x + 0.5 * (q % 2)
    i = floor(s)
    a, b = s - i - 0.5, y - q - 0.5
    d = hypot(a / 0.4, b / 0.46)
    me = 1 + 20 * (i % 2 + 2 * q)
    if d > 1:
        return smoothstep((d - 1) * 0.4, 0, 0.006), 200, (x / 2, y / 2), 0, 1
    if d > 0.92:
        return smoothstep(min(1 - d, d - 0.92) * 0.4, 0, 0.004), me, (d, d), 2, 1
    b = 0.36 - b
    r = hypot(a, b)
    t_ = atan2(a, b) / 1.05 * 6 + 6
    n = floor(t_)
    f = t_ - n
    R = 0.7 + 0.035 * sin(3.14159 * f)
    if r < R and n >= 0 and n < 12 and r > 0.1:
        return smoothstep(min(min(f, 1 - f) * r * 0.175, min(R - r, r - 0.1)), 0, 0.004), me + 1 + n, (r, f), 1, 0.45 + 0.55 * smoothstep(f, 0, 0.7)
    if r < 0.1:
        return smoothstep(0.1 - r, 0, 0.004), me + 14, (a * 4 + 0.5, b * 4 + 0.5), 2, 1
    return smoothstep(min(0.92 - d, 1), 0, 0.006), me + 15, (a + 0.5, b), 3, 1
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
    a, b, sk = uv[0] * L, uv[1] * W, 8220 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 8220) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 8220))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 8220))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 8220) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 8220) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 8220) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 8220)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 8220) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 8220), W * (0.1 + 0.8 * rnd(me, 16 + k, 8220)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 8220))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1886).value, tile_random(t.id, seed=5608).value
line = w.grain
body = ramp(line, [(0.0, "#4d1f15"), (0.33, "#6e2f20"), (0.67, "#8c432d"), (1.0, "#a65c40")])
body = mix(body, ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")]), t.kind.threshold(2.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = body * mix("#7a4a28", "#ffffff", t.shade)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
