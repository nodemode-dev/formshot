# Oak barrel, 90 cm across: curved staves bound by riveted iron hoops, red wine that has seeped and dried
wine  = 0.4  # wine stains
rust  = 0.4  # rust on the hoops
@pixel(units=8, out="height id uv iron rivet joint")
def cask(x, y):
    x, y = (x + 0.5) % 8, (y + 0.2) % 8
    i = floor(x)
    u = x - i
    e = min(u, 1 - u)
    hoop, riv, z = 0, 0, 9
    for k in range(4):
        c = 0.7 + 1.35 * k + 1.2 * (k > 1.5)
        d = abs(y - c)
        z = min(z, d)
        if d < 0.3:
            hoop = 1
            riv = smoothstep(hypot((x - 2.2 - 1.9 * k) % 8 - 0.25 - 0.5 * ((x - 2.2 - 1.9 * k) % 8 > 0.5), d), 0.1, 0.05)
            lap = (x - 2 - 1.9 * k) % 8
    if hoop > 0:
        return 0.86 + 0.05 * smoothstep(z, 0.3, 0.26) + 0.09 * riv - 0.03 * (lap > 1), 40, (x / 8, y / 8), 1, riv, smoothstep(z, 0.28, 0.3) * 0.5
    return 0.6 * smoothstep(e, 0.0, 0.05) + 0.1 * (1 - (2 * u - 1) ** 2), 1 + i, (y / 8, u), 0, 0, max(smoothstep(e, 0.03, 0.006), 0.6 * smoothstep(z, 0.42, 0.3))
t    = cask()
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
    a, b, sk = uv[0] * L, uv[1] * W, 2417 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2417) < 0.05:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2417))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2417))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2417) - 0.5) - near + 0.075 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.15 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2417) + 0.39 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2417) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 4 * (0.75 + 0.5 * rnd(me, 7, 2417)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2417) < 0.2:
            ca, cb = L * rnd(me, 13 + k, 2417), W * (0.1 + 0.8 * rnd(me, 16 + k, 2417)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2417))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=6717).value
d    = fine_detail(size=0.025, specks=0.4, pits=0.25, seed=1547)
seep = weather(t.height, id=t.id, amount=0.45, run_length=0.25, run_width=0.008, seed=1993)
soft = fbm(freq=4, octaves=7, gain=0.63, seed=6112)
oak  = ramp(w.grain, [(0, "#6f4c2d"), (0.5, "#a07548"), (1, "#c39a68")]) * (0.74 + 0.35 * r) * (0.75 + 0.5 * d.tone)
oak  = mix(oak, "#4a1a20", ((seep.runs + 0.8 * seep.grime * soft) * wine * 1.4).clamp() * 0.85)
oak  = mix(oak, "#1f1712", (t.joint * 0.85 + 0.7 * w.checks).clamp())
red  = (fbm(freq=10, octaves=7, gain=0.68, seed=4726) - 0.74 + 0.5 * rust).smoothstep(0, 0.12)
bare = t.iron * (1 - red).threshold(0.5)
iron = mix(mix("#4b2c1d", "#8f532d", d.tint), mix("#8b8987", "#acaaa7", d.tone), bare) * (1 - 0.3 * t.joint * t.iron)
material(relief=0.02, tile_size=0.9, base=surface(albedo=mix(oak, iron, t.iron), roughness=mix(0.74 + 0.1 * d.tone, 0.86 - 0.4 * bare, t.iron), height=t.height + 0.05 * w.height * (1 - t.iron) + 0.02 * d.height, metallic=bare))
