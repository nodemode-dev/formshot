# Oval inlay on crossbanded panels, 70 cm across: neoclassical cabinet doors, a petalled oval in flamed mahogany with white stringing and cut corners
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=2, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.037) % 2, (y + 0.037) % 2
    i = floor(x)
    u, v = x - i - 0.5, y - 1
    q = min(0.5 - abs(u), 1 - abs(v))
    me = 1 + 40 * i
    if q < 0.075:
        s = v
        if 0.5 - abs(u) > 1 - abs(v):
            s = u
        n = floor(s * 8)
        return smoothstep(min(min(q, 0.075 - q), abs((0.5 - abs(u)) - (1 - abs(v))) * 0.7 + 0.002), 0, 0.005), 300 + i + 2 * n, (q * 12, s * 8 - n), 2
    c = hypot(0.4 - abs(u), 0.9 - abs(v)) - 0.11
    b = min(min(0.4 - abs(u), 0.9 - abs(v)), c)
    d = hypot(u / 0.2, v / 0.3)
    if abs(b) < 0.008 and c > -0.009 or abs(d - 1) < 0.05:
        return 1, me, (u + 0.5, v), 1
    if d < 0.95:
        t_ = atan2(v / 0.3, u / 0.2) / 6.28319 * 16
        n = floor(t_)
        f = t_ - n
        if d < 0.2:
            return smoothstep(0.2 - d, 0, 0.02), me + 1, (u * 9 + 0.5, v * 6 + 0.5), 1
        R = 0.78 + 0.14 * sin(3.14159 * f)
        if d < R:
            return smoothstep(min(min(R - d, d - 0.2) * 0.2, min(f, 1 - f) * d * 0.08), 0, 0.004), me + 2 + n % 16, (d, f), 3
        return smoothstep((d - R) * 0.2, 0, 0.004), me + 20, (u + 0.5, v + 0.5), 4
    return smoothstep(min(abs(b), abs(d - 1) * 0.2), 0, 0.005), me + 21, (v * 0.5 + 0.5, u + 0.5), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 6875 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6875) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6875))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6875))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6875) - 0.5) - near + 0.2 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.4 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6875) + 1.04 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6875) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 6875)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6875) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 6875), W * (0.1 + 0.8 * rnd(me, 16 + k, 6875)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6875))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3805).value, tile_random(t.id, seed=3703).value
line = w.grain
body = ramp(line, [(0.0, "#4d1f15"), (0.33, "#6e2f20"), (0.67, "#8c432d"), (1.0, "#a65c40")])
body = mix(body, ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#2f1712"), (0.33, "#4f281c"), (0.67, "#6d3b28"), (1.0, "#875239")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")]), t.kind.threshold(2.5))
body = mix(body, ramp(line, [(0.0, "#3c4a2c"), (0.33, "#50603a"), (0.67, "#66774b"), (1.0, "#7e8e60")]), t.kind.threshold(3.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.7, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
