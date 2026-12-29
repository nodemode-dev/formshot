# Trellis and floret marquetry, 45 cm across: pale double lines crossing on the slant, a four-petalled flower in every lozenge
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=4, out="height id uv kind")
def lay(x, y):
    a, b = (x + y) / 2, (x - y) / 2
    i, j = floor(a), floor(b)
    u, v = a - i - 0.5, b - j - 0.5
    me = 1 + 12 * ((i + j) % 4 + 4 * ((i - j) % 4))
    big = 0.5 - max(abs(u), abs(v))
    if abs(big - 0.045) < 0.012:
        return smoothstep(0.012 - abs(big - 0.045), 0, 0.005), me, (u + v, u - v), 1
    r = hypot(u, v)
    t_ = atan2(v, u) / 1.5708 + 0.5
    m = floor(t_)
    f = (t_ - m - 0.5) * 1.5708
    p, q = r * cos(f), r * sin(f)
    c = 0.105 - hypot(p - 0.135, q * 1.15)
    if r < 0.045:
        return smoothstep(0.045 - r, 0, 0.005), me + 1, (u * 5 + 0.5, v * 5 + 0.5), 3
    if c > 0:
        return smoothstep(min(c, r - 0.045), 0, 0.005), me + 2 + m % 4, (p * 4, q * 4 + 0.5), 2
    if big > 0.045 and 0.02 - abs(q) > 0 and p > 0.23 and p < 0.3:
        return smoothstep(0.02 - abs(q), 0, 0.005), me + 6, (p, q * 20 + 0.5), 3
    e = min(-c, abs(big - 0.045) - 0.012)
    return smoothstep(e, 0, 0.005), 500 + me * (big > 0.045), (u + 0.5, v + 0.5), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 4830 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4830) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4830))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4830))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4830) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4830) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4830) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 4830)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4830) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 4830), W * (0.1 + 0.8 * rnd(me, 16 + k, 4830)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4830))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2428).value, tile_random(t.id, seed=8066).value
line = w.grain
body = ramp(line, [(0.0, "#a5604a"), (0.33, "#bf7d62"), (0.67, "#d49a7e"), (1.0, "#e4b79b")])
body = mix(body, ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#3f1a33"), (0.33, "#5c2849"), (0.67, "#75395f"), (1.0, "#8c5076")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#3c4a2c"), (0.33, "#50603a"), (0.67, "#66774b"), (1.0, "#7e8e60")]), t.kind.threshold(2.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.45, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
