# Mansion weave parquet, 1.6 m across: long boards passing over and under round small finger squares, no frame, honey oak
vary = 0.5  # how much one piece differs from the next
wear = 0.35  # where feet have worn it pale
@helper
def lattice(p, q, P, w):
    k, l = floor(p / P), floor(q / P)
    a, b = p - (k + 0.5) * P, q - (l + 0.5) * P
    up = (k + l) % 2
    if abs(a) < w / 2 and (abs(b) >= w / 2 or up < 0.5):
        if up > 0.5:
            l += sign(b)
            b -= sign(b) * P
        return min(w / 2 - abs(a), P - w / 2 - abs(b)), 1 + 4 * (k + 8) + 80 * (l + 8), b / (2 * P - w) + 0.5, a / w + 0.5, 0
    if abs(b) < w / 2:
        if up < 0.5:
            k += sign(a)
            a -= sign(a) * P
        return min(w / 2 - abs(b), P - w / 2 - abs(a)), 2 + 4 * (k + 8) + 80 * (l + 8), a / (2 * P - w) + 0.5, b / w + 0.5, 0
    k, l = round(p / P), round(q / P)
    s = P - w
    a, b = (p - k * P) / s, (q - l * P) / s
    return (0.5 - max(abs(a), abs(b))) * s, 3 + 4 * (k + 8) + 80 * (l + 8), a + 0.5, b + 0.5, 1

@pixel(units=6, out="height id uv kind")
def lay(x, y):
    e, me, a, b, f = lattice(x, y, 1, 0.3)
    k, l = floor(me / 4) % 20, floor(me / 80)
    if f > 0.5:
        n = floor(b * 4)
        b = b * 4 - n
        e = min(e, min(b, 1 - b) * 0.175)
        me = 3 + 4 * (n + 1)
    else:
        me = me % 4
    return smoothstep(e, 0.004, 0.022), 1 + me + 40 * ((k + 4) % 6 + 6 * ((l + 4) % 6)), (a, b), f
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
    a, b, sk = uv[0] * L, uv[1] * W, 3723 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3723) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3723))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3723))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3723) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3723) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3723) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 3723)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3723) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 3723), W * (0.1 + 0.8 * rnd(me, 16 + k, 3723)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3723))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1405).value, tile_random(t.id, seed=1887).value
soft = fbm(freq=4, octaves=7, gain=0.66, seed=2898)
line = w.grain
body = ramp(line, [(0.0, "#5b3a1e"), (0.33, "#86592f"), (0.67, "#ab7d48"), (1.0, "#cba56e")])
body = mix(body, ramp(line, [(0.0, "#a4835a"), (0.33, "#c2a377"), (0.67, "#d5bb91"), (1.0, "#e3cfab")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
