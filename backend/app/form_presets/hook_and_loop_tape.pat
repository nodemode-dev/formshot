# Hook and loop tape, 3 cm across: one half stiff rows of tiny hooks, the other half a tangle of soft loops, black fastener close up
tangled = 0.5      # how wild the loops are
@pixel(units=24, out="t side id")
def hooks(x, y):
    best, me = 0, 0
    if x > 12:
        return 0, 1, 0
    j = floor(y)
    for m in range(2):
        jj = j + m
        for n in range(2):
            i = floor(x) - n
            if i >= 0 and i < 11:
                ox, oy = x - i - 0.3 + 0.12 * (rnd(i, jj % 24, 821) - 0.5), y - jj + 0.05
                s = 1 - 2 * (jj % 2)
                px = ox * s + 0.35 * (1 - s) / 2
                r = hypot(px - 0.2, oy + 0.45)
                z = 0
                if oy > -0.5 and oy < 0:
                    z = 0.55 * sqrt(max(1 - ((px - 0.02) / 0.1) ** 2, 0)) * (1 + 0.6 * (-oy))
                if oy <= -0.38:
                    z = max(z, (0.95 - 0.35 * max(px - 0.2, 0)) * sqrt(max(1 - ((r - 0.19) / 0.095) ** 2, 0)))
                if z > best:
                    best, me = z, 1 + i + 24 * (jj % 24)
    return best, 0, me
p    = hooks()
def loops(n, wide, s):
    return scratches(count=n, length=(0.05, 0.12), width=wide, angle_spread=360, curve=1.0, depth=(0.5, 1), profile="round", seed=s)
a, b, c = loops(int(900 + 900 * tangled), 0.0055, 361), loops(1200, 0.0045, 275), loops(1200, 0.0036, 45)
lp   = max(max(a, 0.75 * b), 0.55 * c)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=788)
rib  = waves(shape="sine", freq=(48, 24))
half = p.side.blur(0.002)
hk   = mix(mix("#26262a", "#36363b", rib), mix("#4a4b52", "#a2a4ad", p.t), p.t.smoothstep(0.05, 0.3))
lo   = mix("#1f1f23", "#7d7e88", (lp * 0.9 + 0.15 * fine).clamp())
material(relief=0.045, tile_size=0.03, base=surface(albedo=mix(hk, lo, half), roughness=mix(0.38 + 0.15 * fine, 0.72 + 0.15 * fine, half), height=mix(0.08 * rib + 0.8 * p.t, 0.12 + 0.5 * lp, half)))
