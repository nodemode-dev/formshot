# Stencil spray layers, 1.2 m across: cut-card shapes sprayed one on another in chalky pink, black and teal, leaves, arrows and grids with bridges, soft underspray and ghosts of card edges
@pixel(units=4, out="height id rm")
def sten(x, y):
    best, me, o_rm = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2491 + q)), y - j - (0 + 1 * rnd(a0, b0, 2492 + q))
                an = 1.5708 * floor(4 * rnd(a0, b0, 2493 + q)) + 0.25 * (rnd(a0, b0, 2493 + q + 5) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2494 + q)
                kd = floor(4 * rnd(a0, b0, 2494 + q))
                sz = 0.5 + 0.2 * lf
                rr, aa = hypot(u, v), atan2(v, u)
                if kd == 0:
                    t = u / sz
                    w_ = 0.36 * sz * (1 - t * t)
                    g = (t - abs(v) / sz * 0.8) * 5
                    e = min(min(w_ - abs(v), abs(v) - 0.025), abs(g - floor(g) - 0.5) * 0.12 - 0.012)
                elif kd == 1:
                    e = min(0.11 - abs(v), min(u + sz, 0.25 * sz - u))
                    e = max(e, min(sz - u - abs(v) * 1.6, u - 0.3 * sz))
                elif kd == 2:
                    p_, w_ = u / sz * 3, v / sz * 3
                    e = min(0.36 - max(abs(p_ - round(p_)), abs(w_ - round(w_))), 1.4 - max(abs(p_), abs(w_))) * 0.2
                else:
                    g = aa / 6.2832 * 8
                    e = min(min(0.07 - abs(rr - sz * 0.75), abs(g - round(g)) * 0.7854 * rr - 0.025), 9)
                    e = max(e, sz * 0.36 - rr)
                hh = 0.2 + 0.25 * k + 0.2 * rnd(a0, b0, 2495 + q)
                rm = e
                ds = e
                if e > 0 and hh > best:
                    best, me, o_rm = hh, 1 + a0 + 4 * b0 + 16 * k, rm
    return best, me, o_rm
under = 0.5        # paint that crept under the card
s    = sten()
r    = tile_random(s.id, seed=2496).value
mist = fbm(freq=128, octaves=3, gain=1.0, seed=2497)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=2498)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2499)
on   = s.height.smoothstep(0.02, 0.04) * (0.6 + 0.6 * soft + 0.35 * mist).smoothstep(0.55, 0.8)
hal  = (s.height.smoothstep(0.02, 0.04).blur(0.012) * under * 1.2 - 0.75 * mist).smoothstep(0, 0.35)
g1   = scatter(count=16, shape="square", size=0.13, scale=(0.7, 1), profile="flat", softness=0, outline="clean", angle=0, angle_spread=20, seed=2500)
gh   = (g1.height.blur(0.004) - g1.height).clamp().smoothstep(0, 0.3) * (soft - 0.3).smoothstep(0, 0.2)
hue  = ramp(r, [(0, "#e58a98"), (0.3, "#29282c"), (0.52, "#2f8c8a"), (0.74, "#ecd9b0"), (0.88, "#d8583a")], interpolation="constant")
wall = mix("#c4beb0", "#dcd6c8", 0.6 * soft + 0.4 * fine)
material(relief=.0015, tile_size=1.2, base=surface(albedo=mix(mix(mix(wall, "#5a8f90", gh * 0.7), "#8f7a88", hal * 0.7), hue * (0.92 + 0.14 * fine), on), roughness=0.84 - 0.12 * on + 0.08 * fine, height=0.5 * fine + 0.2 * on + 0.1 * soft))
