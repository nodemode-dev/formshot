# Comic book halftone bursts, 30 cm across: jagged explosion stars in yellow and red over blue dots that grow and shrink, old pulp printing
folds = 0.2   # how far the folds stand up
aged = 0.45   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color")
def drawn(x, y):
    u, v = (x + y) * 14, (x - y) * 14
    s = 0.24 + 0.2 * sin(3.14159 * (x - y))
    c = mix("#e9e2cc", "#4f9ac0", ink((s - hypot(near(u, 1), near(v, 1))) / 20))
    for k in range(4):
        X, Y = 0.5 + (k % 2), 0.45 + floor(k / 2) + 0.12 * (k % 2)
        R = 0.46 - 0.12 * ((k * 3) % 4 == 1)
        px, py = near(x - X, 2), near(y - Y, 2)
        r, a = hypot(px, py), atan2(py, px) + 6.28318 + 0.3 * k
        n = 13
        t = fract(a / 6.28318 * n)
        i = floor(a / 6.28318 * n) % n
        z = 0.62 + 0.38 * (0.5 + 0.5 * rnd(i, k, 911))
        d = R * mix(0.52, z, 1 - abs(2 * t - 1)) - r
        e = R * 0.68 * mix(0.52, z, 1 - abs(2 * t - 1)) - r
        A, B = "#ecc52f", "#d9402f"
        if k % 3 == 0:
            A, B = "#d9402f", "#ecc52f"
        c = mix(c, "#26262a", ink(0.03 + (R * mix(0.52, z, 1 - abs(2 * t - 1)) - hypot(px - 0.02, py - 0.02))))
        c = mix(c, "#26262a", ink(d + 0.014))
        c = mix(c, A, ink(d))
        h_ = clamp(0.5 - 1.1 * r / R, 0, 1) + 0.12
        c = mix(c, "#f0ead6", ink(min(d, (h_ - hypot(near(u, 1), near(v, 1))) / 20) ))
        c = mix(c, "#26262a", ink(e + 0.01))
        c = mix(c, B, ink(e))
        c = mix(c, "#f0ead6", ink(min(e, (0.42 - 1.2 * r / R - hypot(near(u, 1), near(v, 1)) + 0.1) / 20)))
    return c
p    = drawn()
lay  = folded(count=(1, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=113)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=114)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=115)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=116), amount=0.05, freq=4, seed=117)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0027, tile_size=0.3, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.82 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.06 * fib + 0.05 * pulp))
