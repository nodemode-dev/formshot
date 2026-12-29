# Waney edge siding, 2 m across: overlapping boards left with the natural wavy edge of the tree, a rim of bark along the bottom
vary = 0.5  # how much one piece differs from the next
sun  = 0.35  # bleached by the sun
@helper
def low_edge(x, j):
    return j + 1 + 0.24 * noise(x, 0, 2.6, 99, 41 + j % 7) + 0.09 * noise(x, 0, 0.9, 99, 61 + j % 7) + 0.02 * noise(x, 0, 0.25, 99, 81 + j % 7)

@pixel(units=7, out="height id uv joint bark")
def lay(x, y):
    j = floor(y) - 1
    for k in range(3):
        if y > low_edge(x, j):
            j += 1
    b = low_edge(x, j)
    d = b - y
    up = y - low_edge(x, j - 1)
    return 0.95 - 0.5 * d - 0.35 * smoothstep(d, 0.05, 0), 1 + (j + 7) % 7, (x / 7, d / 1.5), smoothstep(up, 0.07, 0.0) * 0.7, smoothstep(d + 0.03 * noise(x, y, 0.3, 0.1, 42), 0.1, 0.06)
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.214
    a, b, sk = uv[0] * L, uv[1] * W, 7618 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7618) < 0.5:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7618))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7618))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7618) - 0.5) - near + 0.15 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.3 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7618) + 0.78 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7618) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 7618)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7618) < 0.25:
            ca, cb = L * rnd(me, 13 + k, 7618), W * (0.1 + 0.8 * rnd(me, 16 + k, 7618)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7618))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=8784).value, tile_random(t.id, seed=4478).value
line = w.grain
body = ramp(line, [(0.0, "#8d5530"), (0.33, "#b1764a"), (0.67, "#c99565"), (1.0, "#dcb185")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=5611)
body = body * (0.8 + 0.4 * d.tone)
pale = fbm(freq=2, octaves=6, gain=0.6, seed=8102).smoothstep(0.3, 0.65) * sun
body = mix(body, mix("#8f8779", "#c4bbaa", line), pale * 0.8)
rind = mix("#3a2a20", "#7a5c45", d.tone)
body = mix(body, rind, t.bark)
material(relief=0.04, tile_size=2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.76 + 0.1 * (1 - line) + 0.2 * pale, height=t.height + 0.05 * w.height))
