# Toon patched cloth, 1 m across: crooked patches in teal, plum and mustard over each other, fat cream stitches all round, soft wrinkles
@pixel(units=4, out="height id s_ rm")
def patches(x, y):
    best, me, o_s_, o_rm = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0.15 + 0.7 * rnd(a0, b0, 491 + q)), y - j - (0.15 + 0.7 * rnd(a0, b0, 492 + q))
                an = 0.9 * (rnd(a0, b0, 493 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 494 + q)
                a1, b1 = 0.42 + 0.3 * lf, 0.36 + 0.3 * rnd(a0, b0, 494 + q)
                e = -box(u, v, a1, b1, 0.08) + 0.02 * noise(x, y, 0.3, 0.3, 495)
                z = rnd(a0, b0, 496 + q)
                hh = 0.2 + 0.6 * z + 0.08 * smoothstep(e, 0, 0.05)
                s_ = 0
                w_ = u
                if a1 - abs(u) < b1 - abs(v):
                    w_ = v
                g = w_ * 7
                s_ = smoothstep(abs(e - 0.085), 0.022, 0.014) * smoothstep(abs(g - floor(g) - 0.5), 0.34, 0.28)
                rm = e
                if e > 0 and hh > best:
                    best, me, o_s_, o_rm = hh, 1 + a0 + 4 * b0 + 16 * k, s_, rm
    return best, me, o_s_, o_rm
wrinkle = 0.5      # softness of the folds
s    = patches()
r    = tile_random(s.id, seed=497).value
brush = warp(fbm(freq=7, octaves=3, gain=0.45, seed=498), amount=0.03, freq=5, seed=499)
fold = warp(fbm(freq=4, octaves=3, gain=0.45, mode="ridged", seed=500), amount=0.06, freq=4, seed=501)
col  = ramp(r, [(0, "#2f8086"), (0.18, "#7a3f6c"), (0.36, "#d6a23c"), (0.52, "#4a6a9c"), (0.68, "#b85644"), (0.84, "#6f8f4a")], interpolation="constant")
dot_ = tiles(count=(24, 24), row_offset=0.5, gap=0.0136, bevel=0.0, corner=0.014, seed=502).height * (tile_random(s.id, seed=503).value - 0.6).smoothstep(0, 0.01)
col  = mix(col, col * 1.6, dot_ * 0.6)
col  = mix(col * 0.8, col * 1.08, (0.6 * fold + 0.5 * brush).smoothstep(0.5, 0.56))
wv   = weave(count=120)
material(relief=0.025, tile_size=1.0, base=surface(albedo=mix(mix("#3c2c40", col, s.rm.smoothstep(0.0, 0.02)), "#efe4c8", s.s_), roughness=0.88, height=0.7 * s.height + 0.2 * wrinkle * fold + 0.16 * s.s_ + 0.03 * wv.height))
