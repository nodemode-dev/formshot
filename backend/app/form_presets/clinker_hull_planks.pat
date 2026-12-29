# Clinker hull, 1.6 m across: overlapping strakes of varnished larch sweeping to the bow, copper rivets along every lap
varnish= 0.6  # gloss of the varnish
salt  = 0.3  # dull salty patches
@pixel(units=6, out="height id uv rivet joint")
def hull(x, y):
    s = y + 0.35 * sin(6.28319 * x / 6)
    j = floor(s)
    v = s - j
    z = x * 1.5
    c = hypot((z - round(z)) / 1.5, v - 0.86)
    n = smoothstep(c, 0.05, 0.03)
    return 0.3 + 0.55 * v - 0.5 * smoothstep(v, 0.96, 1) + 0.05 * n - 0.03 * (v - 0.5) ** 2, 1 + j % 6, (x / 6, v), n, max(smoothstep(v, 0.05, 0.0) * 0.9, 0.5 * smoothstep(c, 0.075, 0.045) * (1 - n))
t    = hull()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.167
    a, b, sk = uv[0] * L, uv[1] * W, 3391 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3391) < 0.3:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3391))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3391))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3391) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3391) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3391) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 3391)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3391) < 0.05:
            ca, cb = L * rnd(me, 13 + k, 3391), W * (0.1 + 0.8 * rnd(me, 16 + k, 3391)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3391))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=6822).value
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=3020)
dull = fbm(freq=5, octaves=7, gain=0.64, seed=2530).smoothstep(0.45, 0.72) * salt
wood = ramp(w.grain, [(0, "#7a3f1a"), (0.45, "#b06a30"), (0.8, "#d08d4b"), (1, "#e0a868")]) * (0.8 + 0.3 * r) * (0.85 + 0.3 * d.tone)
wood = mix(mix(wood, "#3f1f10", (0.6 * w.knots + t.joint).clamp()), "#cdbda6", dull * 0.45)
copper = mix("#c98a68", "#8f9a80", d.tint * 0.35 + 0.3 * dull)
bare = t.rivet.threshold(0.5)
material(relief=0.03, tile_size=1.6, base=surface(albedo=mix(wood, copper, bare), roughness=mix(0.42 - 0.3 * varnish + 0.4 * dull, 0.4, bare), height=t.height + 0.03 * w.height * (1 - bare), metallic=bare))
