# Chunky glitter, 6 cm across: hexagon, star and strip flakes of foil in several sizes set in clear glue, holographic pink, gold, mint and silver, tilted every way
@pixel(units=13, out="height id tl")
def flake(x, y):
    best, me, o_tl = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 13, j % 13
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2381 + q)), y - j - (0 + 1 * rnd(a0, b0, 2382 + q))
                an = 6.2832 * rnd(a0, b0, 2383 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2384 + q)
                kd = floor(5 * rnd(a0, b0, 2384 + q))
                sz = 0.3 + 0.42 * lf * lf
                f = atan2(v, u)
                rr = hypot(u, v)
                g = f / 1.0472
                e = sz - rr * cos((g - floor(g + 0.5)) * 1.0472)
                if kd == 1:
                    e = min(0.1 - abs(v), sz * 1.6 - abs(u))
                if kd == 2:
                    g = f / 1.25664
                    p_ = abs(g - floor(g + 0.5)) * 1.25664
                    e = sz * (1.15 - 0.95 * p_ / 0.62832 * (1.2 - 0.35 * p_ / 0.62832)) - rr
                tx, ty = rnd(a0, b0, 2385 + q) - 0.5, rnd(a0, b0, 2386 + q) - 0.5
                hh = 0.15 + 0.6 * rnd(a0, b0, 2387 + q) + 0.3 * (tx * px + ty * py)
                tl = 0.5 + tx + 0.4 * ty
                if e > 0 and hh > best:
                    best, me, o_tl = hh, 1 + a0 + 13 * b0 + 169 * k, tl
    return best, me, o_tl
holo = 0.5         # rainbow of the foil
s    = flake()
r    = tile_random(s.id, seed=2388).value
base_ = ramp(r, [(0, "#e88ab0"), (0.24, "#e6c068"), (0.48, "#9adcc4"), (0.68, "#d4d6d8"), (0.88, "#b49ae0")], interpolation="constant")
bow  = ramp((s.tl * 1.7 + 0.5 * r).fract(), [(0, "#f08ab0"), (0.25, "#f0d080"), (0.5, "#8ae8c0"), (0.75, "#8ab4f0"), (1, "#f08ab0")])
on   = s.height.threshold(0.02)
sm   = worley(scale=120, seed=2389)
sr   = tile_random(sm.id, seed=2390).value
dust = mix("#b0a0b0", "#e4dce4", sr)
glue = fbm(freq=6, octaves=3, seed=2391)
material(relief=.018, tile_size=0.06, base=surface(albedo=mix(dust, mix(base_, bow, holo * 0.8) * (0.72 + 0.4 * s.tl), on), roughness=mix(0.3 + 0.2 * sr, 0.12 + 0.12 * r, on), height=mix(0.1 + 0.08 * sr, s.height, on) + 0.05 * glue, metallic=on))
