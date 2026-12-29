# Alcohol ink, 30 cm across: petal-like blooms with feathered rims pushing into each other, magenta, violet and amber thinned to nothing, gold line at the edges
@pixel(units=4, out="height id tt")
def puff(x, y):
    best, me, o_tt = 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 4, j % 4
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2361 + q)), y - j - (0 + 1 * rnd(a0, b0, 2362 + q))
                an = 6.2832 * rnd(a0, b0, 2363 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2364 + q)
                sz = 0.55 + 0.5 * lf
                rr, aa = hypot(px, py), atan2(py, px)
                w_ = 0.16 * noise(x, y, 0.7, 0.7, 2364 + q) + 0.09 * noise(x, y, 0.28, 0.28, 2365 + q) + 0.05 * noise(x, y, 0.11, 0.11, 2366 + q)
                t = (rr + w_) / sz
                e = 1 - t
                hh = 0.1 + 0.8 * rnd(a0, b0, 2367 + q)
                tt = t
                if e > 0 and hh > best:
                    best, me, o_tt = hh, 1 + a0 + 4 * b0 + 16 * k, tt
    return best, me, o_tt
gilt = 0.5         # gold along the rims
s    = puff()
r    = tile_random(s.id, seed=2369).value
soft = warp(fbm(freq=5, octaves=6, gain=0.55, seed=2370), amount=0.1, freq=4, octaves=3, seed=2371)
hue  = ramp(r, [(0, "#b8307c"), (0.22, "#6a3fa8"), (0.42, "#e08a34"), (0.6, "#2f7fa8"), (0.78, "#d85a5c"), (0.9, "#8a3f8c")], interpolation="constant")
den  = (0.2 + 0.55 * s.tt.clamp().pow(3) + 0.5 * (soft - 0.35) + 0.3 * (0.05 - abs(s.tt - 0.93)).smoothstep(0, 0.04) - 0.18 * (0.04 - abs(s.tt - 0.82)).smoothstep(0, 0.04)).clamp()
on   = s.height.smoothstep(0.02, 0.05)
wh   = mix("#e8e2e0", "#f0ece8", soft)
rim  = ((0.035 - abs(s.tt - 0.975)).smoothstep(0, 0.02) * on * (soft - 0.62 + 0.3 * gilt).smoothstep(0, 0.06)).threshold(0.5)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2372)
material(relief=.0012, tile_size=0.3, base=surface(albedo=mix(mix(wh, hue, (den * 1.15).clamp() * on), mix("#c8963c", "#ecca78", fine), rim), roughness=mix(0.18 + 0.12 * soft, 0.26 + 0.14 * fine, rim), height=0.4 + 0.1 * den + 0.3 * rim, metallic=rim))
