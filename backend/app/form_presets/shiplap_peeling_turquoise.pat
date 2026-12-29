# Peeling turquoise shiplap, 1.4 m across: flush boards with a shadow gap, sun-blistered turquoise over old white over silver wood
chips= 0.6  # flaked and worn paint
grime= 0.3  # dirt
@pixel(units=8, out="height id uv joint")
def lay(x, y):
    j = floor(y)
    v = y - j
    z = x / 8 + rnd(j, 1, 23)
    c = abs(z - round(z)) * 8
    e = min(min(v, 1 - v) + 0.008 * fbm(x, y, 0.4, 0.1, 24, 4), c + 0.03)
    return smoothstep(e, 0.02, 0.065) - 0.06 * rnd(j, 2, 23), 1 + j, (x / 8, v), smoothstep(e, 0.045, 0.03)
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
    a, b, sk = uv[0] * L, uv[1] * W, 5074 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5074) < 0.25:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5074))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5074))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5074) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5074) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5074) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 5074)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5074) < 0.3:
            ca, cb = L * rnd(me, 13 + k, 5074), W * (0.1 + 0.8 * rnd(me, 16 + k, 5074)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5074))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1968).value, tile_random(t.id, seed=5142).value
soft = fbm(freq=5, octaves=6, gain=0.66, seed=1755)
line = w.grain
body = ramp(line, [(0.0, "#5c5751"), (0.33, "#7c766e"), (0.67, "#99938a"), (1.0, "#b4aea4")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=3718)
body = body * (0.8 + 0.4 * d.tone)
p    = peel_off(height=t.height, id=t.id, density=soft, amount=0.55 * chips, size=0.03, rough=0.7, edges=0.7, stretch=3, direction="x", seed=4728)
coat = mix("#3f9a98", "#58b0aa", 0.6 * d.tint + 0.4 * r)
p2   = peel_off(height=t.height, id=t.id, density=soft, amount=0.8 * chips, size=0.05, rough=0.7, edges=0.7, stretch=3, direction="x", seed=8361)
coat = mix(coat, mix("#d9d6c8", "#e6e3d6", d.tint), p2.gone)
body = mix(coat * (0.86 + 0.28 * d.tone), body, p.gone)
murk = weather(t.height, id=t.id, amount=0.2 + 0.6 * grime, seed=6619)
body = mix(body, "#4a4236", (0.75 * murk.grime + 0.3 * murk.runs).clamp() * (0.3 + grime))
material(relief=0.009, tile_size=1.4, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=mix(0.42 + 0.2 * d.tone, 0.8, p.gone) + 0.12 * murk.grime, height=t.height + 0.12 * w.height + 0.02 * (1 - p.gone) + 0.02 * p.height))
