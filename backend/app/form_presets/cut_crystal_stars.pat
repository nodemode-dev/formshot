# Cut crystal, 10 cm across: deep wheel cuts in clear lead glass, eight-point stars between fields of tiny sharp diamonds
fire = 0.5         # coloured sparkle
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def cuts(x, y):
    q = 342
    ys = y * 4 + 0.37
    j = floor(ys)
    xs = x * 4 + 0.37
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d, an = hypot(a, b), atan2(b, a)
    if (u + v) % 2 < 0.5:
        f = abs(fract(an * 1.27324 + 0.5) - 0.5) * 2
        f2 = abs(fract(an * 2.54648 + 0.5) - 0.5) * 2
        g = abs(f - 0.0)
        dd = d * sin(f * 0.3927)
        ray = clamp(dd / 0.085, 0, 1)
        dd2 = d * sin(f2 * 0.19635)
        ray2 = clamp(dd2 / 0.05, 0, 1)
        h = 0.25 + 0.65 * min(ray, 0.45 + 0.55 * ray2) 
        h = mix(h, 0.7 - 1.2 * d, smoothstep(d, 0.13, 0.11))
        t = floor(an * 2.54648 * 2)
    else:
        p1, p2 = (a + b) * 5, (a - b) * 5
        q1, q2 = abs(fract(p1) - 0.5), abs(fract(p2) - 0.5)
        h = 0.3 + 0.75 * (0.5 - max(q1, q2)) * 1.6
        t = floor(p1) * 3 + floor(p2) + (q1 > q2) * 7
    e = 0.5 - max(abs(a), abs(b))
    h = min(h, 0.05 + e * 9)
    return h, (1 + u + 4 * v) * (h > 0), a, b, t
p    = cuts()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=351)
g    = tile_random(worley(scale=60, bend=0, seed=359).id, seed=370).value
spark = fract(p.t * 0.37 + 2.3 * p.height + 0.4 * soft)
ice  = ramp(spark, [(0, "#8d9aa6"), (0.3, "#c9d3da"), (0.55, "#eef2f3"), (0.8, "#b5c0c9"), (1, "#8d9aa6")])
rain = ramp(fract(spark * 1.7 + 0.2 * p.t * 0.11), [(0, "#e8b0a4"), (0.25, "#efe0a0"), (0.5, "#a9dcb4"), (0.75, "#a4c4ec"), (1, "#d6b0e4")])
material(relief=0.03, tile_size=0.1, base=surface(albedo=mix(ice, rain, fire * 0.55 * (g - 0.55).smoothstep(0, 0.3)),
    roughness=0.03 + 0.03 * soft, height=(p.height) * (0.4 + 1.2 * depth)))
