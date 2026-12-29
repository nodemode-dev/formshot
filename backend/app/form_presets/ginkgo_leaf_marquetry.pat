# Ginkgo leaf marquetry, 50 cm across: fan-shaped leaves in five yellow woods drifting over near-black bog oak
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=5, out="height id uv kind")
def lay(x, y):
    e, me, kind, a, b = 1, 1, 0, x / 5, y / 5
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            k = i % 5 + 5 * (j % 5)
            t_ = 6.28319 * rnd(k, 1, 57)
            dx, dy = x - i - 0.5 - 0.35 * (rnd(k, 2, 57) - 0.5), y - j - 0.5 - 0.35 * (rnd(k, 3, 57) - 0.5)
            p, q = dx * cos(t_) + dy * sin(t_) + 0.3, dy * cos(t_) - dx * sin(t_)
            r, w = hypot(p, q), atan2(q, p)
            S = 0.55 + 0.12 * rnd(k, 4, 57)
            R = S * (1 - 0.09 * abs(sin(w * 6)) - 0.3 * smoothstep(abs(w), 0.12, 0.0)) * (1 - 0.12 * w * w)
            d = max(r - R, (abs(w) - 0.95) * r)
            st = max(abs(q - 0.35 * p * p) - 0.012, max(p, -p - 0.36))
            if d < 0:
                f = w * 9
                e, me, kind, a, b = min(-d, 0.01 + abs(f - round(f)) * r * 0.1), 10 + k * 20 + floor(f + 9), 1 + floor(3 * rnd(k, 5, 57)), r, f - floor(f)
            elif st < 0:
                e, me, kind, a, b = -st, 9 + k * 20, 1, p, 0.5
            else:
                e = min(e, min(d, st))
    return smoothstep(e, 0, 0.012), me, (a, b), kind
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
    a, b, sk = uv[0] * L, uv[1] * W, 7577 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7577) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7577))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7577))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7577) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7577) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7577) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 7577)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7577) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 7577), W * (0.1 + 0.8 * rnd(me, 16 + k, 7577)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7577))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=4871).value, tile_random(t.id, seed=173).value
line = w.grain
body = ramp(line, [(0.0, "#231d1a"), (0.33, "#2e2723"), (0.67, "#3b332d"), (1.0, "#4a4038")])
body = mix(body, ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#5b3a1e"), (0.33, "#86592f"), (0.67, "#ab7d48"), (1.0, "#cba56e")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#c39f6f"), (0.33, "#d9ba8c"), (0.67, "#e6cfa8"), (1.0, "#eedfc0")]), t.kind.threshold(2.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
