# Old fishing boat planks, 1.2 m across: coat over coat of marine paint, blue above red above white, blistered and scraped to the wood
chips= 0.5  # flaked and worn paint
grime= 0.3  # dirt
@pixel(units=6, out="height id uv joint")
def lay(x, y):
    s = y + 0.16 * sin(6.28319 * x / 6)
    j = floor(s)
    v = s - j
    e = min(v, 1 - v) + 0.012 * fbm(x, y, 0.5, 0.15, 21, 4)
    return smoothstep(e, 0.01, 0.07) - 0.05 * rnd(j % 6, 1, 22), 1 + j % 6, (x / 6, v), smoothstep(e, 0.03, 0.01)
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.167
    a, b, sk = uv[0] * L, uv[1] * W, 1419 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1419) < 0.1:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1419))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1419))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1419) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1419) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1419) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 1419)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1419) < 0.3:
            ca, cb = L * rnd(me, 13 + k, 1419), W * (0.1 + 0.8 * rnd(me, 16 + k, 1419)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1419))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7533).value, tile_random(t.id, seed=815).value
soft = fbm(freq=4, octaves=7, gain=0.58, seed=2346)
line = w.grain
body = ramp(line, [(0.0, "#6f675c"), (0.33, "#8f8678"), (0.67, "#aaa192"), (1.0, "#c0b8a9")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=1479)
body = body * (0.8 + 0.4 * d.tone)
p    = peel_off(height=t.height, id=t.id, density=soft, amount=0.55 * chips, size=0.03, rough=0.7, edges=0.7, stretch=3, direction="x", seed=2869)
coat = mix("#2c5f94", "#3f78ab", 0.6 * d.tint + 0.4 * r)
p2   = peel_off(height=t.height, id=t.id, density=soft, amount=0.8 * chips, size=0.05, rough=0.7, edges=0.7, stretch=3, direction="x", seed=1540)
coat = mix(coat, mix("#a3392c", "#b84d3a", d.tint), p2.gone)
body = mix(coat * (0.86 + 0.28 * d.tone), body, p.gone)
murk = weather(t.height, id=t.id, amount=0.2 + 0.6 * grime, seed=7754)
body = mix(body, "#4a4236", (0.75 * murk.grime + 0.3 * murk.runs).clamp() * (0.3 + grime))
p3   = peel_off(height=t.height, id=t.id, density=soft, amount=0.45 * chips, size=0.02, rough=0.7, edges=0.9, stretch=2, seed=4471)
body = mix(body, mix("#d8d5c9", "#e8e5da", d.tint), p.gone * (1 - p3.gone) * 0.92)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=mix(0.42 + 0.2 * d.tone, 0.8, p.gone) + 0.12 * murk.grime, height=t.height + 0.1 * w.height + 0.02 * (1 - p.gone) + 0.02 * p.height))
