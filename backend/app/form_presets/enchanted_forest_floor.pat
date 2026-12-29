# Enchanted forest floor, 1.2 m across: deep moss with fallen leaves in teal and violet, small mushrooms with glowing caps, drifting points of light
@pixel(units=7, out="height id t u1 v1")
def caps(x, y):
    best, me, o_t, o_u1, o_v1 = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 7, j % 7
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 841 + q)), y - j - (0 + 1 * rnd(a0, b0, 842 + q))
                an = 6.2832 * rnd(a0, b0, 843 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 844 + q)
                sz = (0.12 + 0.24 * lf) * (rnd(a0, b0, 844 + q) > 0.45)
                rr = hypot(px, py) * (1 + 0.05 * cos(5 * atan2(py, px)))
                e = sz - rr
                hh = 0.55 + 0.35 * sqrt(max(1 - (rr / max(sz, 0.01)) ** 2, 0)) * (0.5 + sz * 2)
                t = rr / max(sz, 0.01)
                u1, v1 = px / max(sz, 0.01) * 2.2, py / max(sz, 0.01) * 2.2
                if e > 0 and hh > best:
                    best, me, o_t, o_u1, o_v1 = hh, 1 + a0 + 7 * b0 + 49 * k, t, u1, v1
    return best, me, o_t, o_u1, o_v1
glow = 0.6         # light of the mushrooms
s    = caps()
on   = s.height.smoothstep(0.05, 0.1)
@pixel(units=1, out="d")
def freckles(x, y):
    a, b = s.u1(x, y), s.v1(x, y)
    return smoothstep(hypot(a - floor(a) - 0.5, b - floor(b) - 0.5), 0.26, 0.2)
fr   = freckles().d * on * (1 - s.t.smoothstep(0.75, 0.9))
halo = on.blur(0.02)
moss = plants(habit="rosette", density=0.8 + 0 * on, count=900, size=0.035, leaf=0.006, fullness=0.8, dead=0.1, seed=846)
lv   = scatter(count=130, shape="leaf", size=0.05, scale=(0.5, 1), aspect=0.42, value=(0.3, 1), seed=847)
lm   = lv.height.smoothstep(0.05, 0.1)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=848)
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, seed=849)
mc   = mix("#1f3a2c", "#6f9a4a", (1.4 * moss.height + 0.5 * soft - 0.1).clamp()) * (0.7 + 0.6 * d.tone)
lc   = ramp(tile_random(lv.id, seed=850).value, [(0, "#2f7a80"), (0.3, "#5d4a94"), (0.6, "#8a5a80"), (0.8, "#4f8f7a")], interpolation="constant") * (0.7 + 0.55 * d.tone)
cap  = mix("#5fd8d0", "#2f7fb8", s.t.pow(2))
col  = mix(mix(mc, lc, lm), mix(cap, "#e6f7ee", fr), on)
sp   = scatter(count=240, size=0.0045, scale=(0.3, 1), softness=1, outline="clean", seed=851)
material(relief=0.06, tile_size=1.2, base=surface(albedo=mix(col, "#e0f7c8", sp.height.smoothstep(0.3, 0.6)), roughness=mix(0.88, 0.35, on), height=mix(0.5 * moss.height + 0.25 * soft + 0.16 * lv.height * lm, s.height, on), emissive=("#3fe0d8" * (on * (0.4 + 0.8 * fr + 0.7 * (1 - s.t).clamp()) + 0.55 * halo * (1 - on)) + "#d8ff90" * sp.height * 2) * glow * 1.4))
