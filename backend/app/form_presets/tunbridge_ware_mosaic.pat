# Tunbridge ware mosaic, 12 cm across: a posy worked in hundreds of tiny square sticks of coloured wood, end grain up
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
rose = [0,0,0,0,0,3,0,0, 0,3,0,0,3,3,0,0, 3,3,3,0,3,0,2,2, 0,3,3,3,0,2,1,1, 0,0,3,0,2,1,4,1, 0,0,0,2,1,4,1,2, 0,3,2,1,4,1,2,4, 3,0,2,1,1,2,4,4]
@pixel(units=48, out="height id uv kind")
def lay(x, y):
    i, j = floor(x), floor(y)
    u, v = x - i, y - j
    a, b = i % 24, j % 24
    kind = 0
    if a < 1 or b < 1:
        kind = 4 * ((a + b) % 2)
    elif a < 2 or b < 2 or a > 22 or b > 22:
        kind = 2
    elif abs(a - 12) < 8 and abs(b - 12) < 8:
        kind = rose[(7 - floor(abs(a - 12))) + 8 * (7 - floor(abs(b - 12)))]
        if (a - 12) * (b - 12) < 0 and kind == 3:
            kind = 3
    return smoothstep(min(min(u, 1 - u), min(v, 1 - v)) + 0.04 * noise(x, y, 0.7, 0.7, 5), 0.02, 0.16), 1 + i + 48 * j, (u, v), kind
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
    a, b, sk = uv[0] * L, uv[1] * W, 344 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 344) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 344))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 344))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 344) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 344) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 344) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 344)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 344) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 344), W * (0.1 + 0.8 * rnd(me, 16 + k, 344)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 344))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6730).value, tile_random(t.id, seed=8452).value
soft = fbm(freq=3, octaves=8, gain=0.62, seed=4197)
line = w.grain
body = ramp(line, [(0.0, "#c9b28b"), (0.33, "#dac7a3"), (0.67, "#e6d7b8"), (1.0, "#eee3ca")])
body = mix(body, ramp(line, [(0.0, "#713822"), (0.33, "#934f31"), (0.67, "#ae6a43"), (1.0, "#c28559")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#6e1f10"), (0.33, "#97341b"), (0.67, "#b54c2a"), (1.0, "#c8653f")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#3c4a2c"), (0.33, "#50603a"), (0.67, "#66774b"), (1.0, "#7e8e60")]), t.kind.threshold(2.5))
body = mix(body, ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")]), t.kind.threshold(3.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0008, tile_size=0.12, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
