# Double herringbone parquet, 1.5 m across: zigzag laid two boards wide, smoked and natural oak side by side
vary = 0.5  # how much one piece differs from the next
grain= 0.6  # contrast of the grain
@pixel(units=8, out="height id uv kind")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 8
    if k < 4:
        a, b, s, t_, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t_, o = y - j + 7 - k, x - i, i, j - 7 + k, 1
    n = floor(b * 2)
    f = b * 2 - n
    e = min(min(a, 4 - a), min(f, 1 - f) / 2)
    return smoothstep(e, 0.008, 0.03), 1 + o + 2 * n + 4 * ((s + 8) % 8 + 8 * ((t_ + 8) % 8)), (a / 4, f), n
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
    a, b, sk = uv[0] * L, uv[1] * W, 979 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 979) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 979))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 979))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 979) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 979) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 979) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 979)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 979) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 979), W * (0.1 + 0.8 * rnd(me, 16 + k, 979)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 979))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3869).value, tile_random(t.id, seed=1439).value
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#a4835a"), (0.33, "#c2a377"), (0.67, "#d5bb91"), (1.0, "#e3cfab")])
body = mix(body, ramp(line, [(0.0, "#33271f"), (0.33, "#4a3a2e"), (0.67, "#61503f"), (1.0, "#776450")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.44 + 0.12 * (1 - line), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
