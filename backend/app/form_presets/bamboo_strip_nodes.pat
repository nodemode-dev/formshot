# Bamboo strip board, 50 cm across: narrow flat bamboo strips glued side by side, brown bars where the joints of the cane were
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=20, out="height id uv kind node")
def lay(x, y):
    j = floor(y)
    v = y - j
    z = x / 6.6667 + rnd(j, 1, 93)
    m = floor(z)
    f = z - m - 0.5 + 0.06 * (rnd(j, m % 3, 94) - 0.5)
    n = abs(f) * 6.6667 + 0.1 * noise(x, y, 0.4, 0.4, 95) + 0.12 * (v - 0.5) ** 2
    return smoothstep(min(v, 1 - v), 0.01, 0.09), 1 + j, (x / 20, v), 0, smoothstep(n, 0.22, 0.08) * (0.7 + 0.3 * rnd(j, m % 3, 96)) + 0.35 * smoothstep(abs(n - 0.34), 0.1, 0.02)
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
    a, b, sk = uv[0] * L, uv[1] * W, 5396 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5396) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5396))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5396))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5396) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5396) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5396) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 5396)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5396) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5396), W * (0.1 + 0.8 * rnd(me, 16 + k, 5396)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5396))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3222).value, tile_random(t.id, seed=664).value
line = w.grain
body = ramp(line, [(0.0, "#b0803f"), (0.33, "#c99b57"), (0.67, "#dbb673"), (1.0, "#e8cb92")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = mix(body, "#8a5826", (t.node * 0.8).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0006, tile_size=0.5, base=surface(albedo=mix("#6b4420", body, face), roughness=mix(0.9, (0.3 + 0.1 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
