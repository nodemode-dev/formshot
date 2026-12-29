# River table slab, 1.2 m across: two live-edge walnut slabs with a deep teal resin river between, pale sapwood along the banks
depth = 0.6  # how dark the river is in the middle
polish= 0.75  # polish
@pixel(units=1, out="bank id uv seam")
def river(x, y):
    x, y = (x + 0.08) % 1, (y + 0) % 1
    m = 0.5 + 0.06 * sin(6.28319 * y) + 0.05 * noise(x, y, 9, 0.35, 27)
    w = 0.13 + 0.05 * noise(0.5, y, 9, 0.3, 28) + 0.02 * noise(0.5, y, 9, 0.09, 29) + 0.004 * fbm(0.5, y, 9, 0.03, 30, 3)
    d = abs(x - m) - w
    s = x > m
    return d, 1 + s, (y, (d + 0.02) / 0.42), smoothstep(min(x, 1 - x), 0.004, 0.0015)
t    = river()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.42
    a, b, sk = uv[0] * L, uv[1] * W, 7109 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7109) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7109))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7109))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7109) - 0.5) - near + 0.15 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.3 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7109) + 0.78 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7109) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 9 * (0.75 + 0.5 * rnd(me, 7, 7109)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7109) < 0.3:
            ca, cb = L * rnd(me, 13 + k, 7109), W * (0.1 + 0.8 * rnd(me, 16 + k, 7109)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7109))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
land = t.bank.smoothstep(-0.0015, 0.0015)
fig  = fbm(freq=5, octaves=5, gain=0.6, seed=4201)
sap  = t.bank.smoothstep(0.07, 0.045)
dark = ramp(w.grain, [(0, "#3a2518"), (0.45, "#64432e"), (0.8, "#8a6345"), (1, "#a37b58")]) * (0.8 + 0.4 * fig)
pale = ramp(w.grain, [(0, "#a07a50"), (0.6, "#cda97a"), (1, "#dfc198")])
wood = mix(mix(dark, pale, sap), "#3b2617", t.bank.smoothstep(0.012, 0) * 0.85)
deep = (t.bank * -9).smoothstep(0, 1.1)
swirl = warp(fbm(freq=4, octaves=6, gain=0.55, seed=4951), amount=0.12, freq=3, octaves=3, seed=2805)
teal = mix(mix("#4fb3ae", "#1f7f8c", deep), "#12505f", deep * depth) * (0.8 + 0.45 * swirl)
teal = mix(teal, "#a9dcd6", swirl.smoothstep(0.62, 0.8) * 0.45)
material(relief=0.0006, tile_size=1.2, base=surface(albedo=mix(mix(teal, wood, land), "#1f1510", t.seam * 0.9), roughness=0.42 - 0.34 * polish + 0.05 * w.grain * land, height=0.6 + 0.02 * w.height * land - 0.5 * t.seam))
