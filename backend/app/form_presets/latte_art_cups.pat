# Latte art, 36 cm across: cups of coffee from above, white milk leaves and hearts poured into brown crema, saucers
contrast = 0.6     # contrast of the milk
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t s")
def cups(x, y):
    q = 238
    ys = y * 2 + 0.5
    j = floor(ys)
    xs = x * 2 + 0.5
    i = floor(xs)
    u, v = i % 2, j % 2
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    d = hypot(a, b)
    an = atan2(b, a)
    g = 1.2 * (rnd(u, v, q + 1) - 0.5)
    a2, b2 = a * cos(g) + b * sin(g), b * cos(g) - a * sin(g)
    a2 = a2 + 0.006 * noise(x, y, 0.05, 0.05, q + 9)
    if d < 0.31:
        h = 0.5
        t = 1
        s = 0
        ax = abs(a2)
        if (u + v) % 2 > 0.5:
            top, bot = -0.21, 0.23
            l = clamp((b2 - top) / (bot - top), 0, 1)
            wd = 0.185 * sin(3.1416 * l ** 0.75) ** 0.7
            vv = (b2 + ax * 1.15) * 15
            f = vv - floor(vv)
            s = smoothstep(f, 0.42, 0.5) * smoothstep(f, 1.0, 0.92) * smoothstep(wd - ax, 0, 0.02) * (b2 > top) * (b2 < bot)
            s = max(s, smoothstep(ax, 0.009, 0.004) * (b2 > top) * (b2 < bot))
        else:
            for k in range(4):
                z = 0.2 - 0.045 * k
                by = b2 - 0.02 + 0.015 * k
                hr = hypot(ax - 0.42 * z, by + 0.36 * z)
                e = max(0.52 * z - hr, min(z * 0.85 - ax * 1.0 - max(by, 0) * 0.95 - 0.02, by + 0.36 * z))
                if e > 0:
                    s = 1 - k % 2
                if e > 0 and e < 0.006:
                    s = 0.5
    elif d < 0.345:
        t = 2
        h = 0.62 + 0.36 * sqrt(max(1 - ((d - 0.3275) / 0.0175) ** 2, 0))
    elif d < 0.47:
        t = 2
        h = 0.12 + 0.18 * smoothstep(d, 0.38, 0.47)
    else:
        h = 0.02
    return h, (1 + u + 2 * v) * (h > 0), a, b, t, s
p    = cups()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=248)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=258)
bub  = scatter(count=1800, size=0.0024, scale=(0.2, 1), softness=1, seed=268)
crema = mix("#8f5426", "#bd8347", 0.6 * soft + 0.4 * fine)
milk = mix(crema, "#f0e4cd", p.s * (0.4 + contrast).clamp())
wood = mix("#5b3d28", "#7d5839", aniso_noise(scale=(5, 170), octaves=4, gain=0.7, seed=278))
china = mix("#dfddd8", "#f0eeea", 0.7 + 0.3 * soft)
col  = mix(mix(wood, milk, p.t.smoothstep(0.4, 0.6)), china, p.t.smoothstep(1.4, 1.6))
material(relief=0.04, tile_size=0.36, base=surface(albedo=col,
    roughness=mix(mix(0.6, 0.35, p.t.smoothstep(0.4, 0.6)), 0.1, p.t.smoothstep(1.4, 1.6)), height=(p.height + 0.012 * bub.height * p.t.smoothstep(0.4, 0.6) * p.t.smoothstep(1.6, 1.4)) * (0.4 + 1.2 * depth)))
