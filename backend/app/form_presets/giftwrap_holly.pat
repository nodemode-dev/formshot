# Holly gift wrap, 40 cm across: spiny holly leaves with red berries and gold dots on cream, glossy Christmas wrapping paper
folds = 0.3   # how far the folds stand up
aged = 0.05   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=3, out="color gold")
def drawn(x, y):
    c, g = "#efe6d2", 0
    for k in range(2):
        T = 0.6 + 1.9 * k
        px, py = near(x - 0.25 - 0.5 * k, 1), near(y - 0.25 - 0.5 * k, 1)
        for A in (T, T + 2.2, T + 4.1):
            u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
            t = clamp((u - 0.03) / 0.33, 0, 1)
            w = 0.085 * (4 * t * (1 - t)) ** 0.6 * (0.62 + 0.38 * abs(2 * near(t * 3.5 + 0.5, 1)) ** 1.6)
            d = min(w - abs(v), min(u - 0.03, 0.36 - u))
            c = mix(c, "#efe6d2", ink(d + 0.01))
            c = mix(c, "#2f6b45", ink(d))
            c = mix(c, "#1f4a34", 0.6 * ink(min(d, v)))
            c = mix(c, "#a9c98a", ink(min(d, 0.004 - abs(v))))
            c = mix(c, "#a9c98a", ink(min(d - 0.004, 0.003 - abs(near(u - 0.7 * abs(v), 0.055)))))
        for A in (0.3, 2.4, 4.5):
            qx, qy = px - 0.04 * cos(A), py - 0.04 * sin(A)
            c = mix(c, "#7d1a22", ink(0.046 - hypot(qx, qy)))
            c = mix(c, "#c42f36", ink(0.04 - hypot(qx, qy)))
            c = mix(c, "#f4d9cf", ink(0.009 - hypot(qx + 0.012, qy + 0.014)))
    g = max(ink(0.017 - hypot(near(x - 0.75, 1), near(y - 0.25, 1))), ink(0.017 - hypot(near(x - 0.25, 1), near(y - 0.75, 1))))
    g = max(g, ink(0.009 - hypot(abs(near(x - 0.75, 1)) - 0.045, near(y - 0.25, 1))))
    return c, smoothstep(g, 0.35, 0.65)
p    = drawn()
lay  = folded(count=(1, 2), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.8, uneven=0.3, seed=152)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=153)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=154)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=155), amount=0.05, freq=4, seed=156)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
foil_ = "#d9b566" * (0.84 + 0.24 * pulp)
material(relief=0.0076, tile_size=0.4, base=surface(albedo=mix(tint * (0.88 + 0.12 * fib + 0.1 * pulp), foil_, p.gold), roughness=mix((0.42 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), 0.26 + 0.2 * pulp, p.gold), height=folds * lay.height + 0.03 * fib + 0.025 * pulp, metallic=p.gold))
