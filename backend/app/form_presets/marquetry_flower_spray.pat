# Floral marquetry, 50 cm across: flowers, buds and curling leaves cut from a dozen veneers, shaded with hot sand, on dark walnut
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=2, out="height id uv kind shade")
def lay(x, y):
    e, me, kind, sh, a, b = 1, 1, 0, 1, x / 2, y / 2
    st = 0.5 + 0.22 * sin(3.14159 * y)
    d = abs(x - floor(x) - st) * 0.8 - 0.012
    if d < 0:
        e, me, kind, a, b = -d, 2, 3, y / 2, 0.5
    else:
        e = min(e, d)
    for k in range(6):
        i, z = floor(x), k / 3 + 0.17
        s = 1 - 2 * (k % 2)
        bx = i + 0.5 + 0.22 * sin(3.14159 * z)
        by = z
        dx, dy = (x - bx) * s, y - by
        dy -= 2 * round(dy / 2)
        ca, sa = 0.82, 0.57
        p, q = dx * ca - dy * sa, dy * ca + dx * sa
        w = 0.075 * sin(3.14159 * clamp(p / 0.3, 0, 1)) * (1.15 - p)
        q -= 0.25 * p * p
        d = (abs(q) - w) * 0.8
        if p > 0 and p < 0.3 and d < 0:
            e, me, kind, sh, a, b = min(-d, abs(q) + 0.002), 10 + k + 8 * i + 40 * (q > 0), 3, 0.55 + 0.45 * smoothstep(abs(q), 0, 0.05), p * 3, q * 5 + 0.5
        elif p > 0 and p < 0.3:
            e = min(e, d)
    for k in range(4):
        i = k % 2
        cx, cy = i + 0.5 + (0.27 - 0.54 * (floor(k / 2) % 2)), 0.42 + floor(k / 2)
        dx, dy = x - cx, y - cy
        dx -= 2 * round(dx / 2)
        dy -= 2 * round(dy / 2)
        r = hypot(dx, dy)
        n = 5 + i * 3
        t_ = atan2(dy, dx) / 6.28319 * n + 0.3 * k + n
        m = floor(t_)
        f = t_ - m
        R = 0.13 + 0.075 * sin(3.14159 * f) ** 0.6
        if r < R:
            e, me, kind, sh, a, b = min(R - r, min(f, 1 - f) * r * 5 / n), 100 + k * 10 + m % n, 1 + i, 0.5 + 0.5 * smoothstep(r, 0.03, 0.15), r * 4, f
            if r < 0.045:
                e, me, kind, sh = 0.045 - r, 150 + k, 4, 1
            else:
                e = min(e, r - 0.045)
        else:
            e = min(e, r - R)
    return smoothstep(e, 0, 0.006), me, (a, b), kind, sh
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
    a, b, sk = uv[0] * L, uv[1] * W, 8891 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 8891) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 8891))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 8891))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 8891) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 8891) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 8891) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 8891)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 8891) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 8891), W * (0.1 + 0.8 * rnd(me, 16 + k, 8891)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 8891))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=373).value, tile_random(t.id, seed=8607).value
line = w.grain
body = ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")])
body = mix(body, ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#6e1f10"), (0.33, "#97341b"), (0.67, "#b54c2a"), (1.0, "#c8653f")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#3c4a2c"), (0.33, "#50603a"), (0.67, "#66774b"), (1.0, "#7e8e60")]), t.kind.threshold(2.5))
body = mix(body, ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")]), t.kind.threshold(3.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = body * mix("#6b4a30", "#ffffff", t.shade)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
