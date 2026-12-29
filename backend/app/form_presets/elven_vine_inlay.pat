# Elven inlay, 80 cm across: pale birch panels with silver vines that swing past each other, slim leaves on both sides, mother of pearl buds
@pixel(units=2, out="sil leaf bud")
def vines(x, y):
    sil, lf, bd = 9, 9, 9
    for k in range(4):
        s = 1 - 2 * (k % 2)
        b = 0.5 * k + 0.25
        for w in range(3):
            c = b + 0.17 * s * sin(3.1416 * y + 1.5708 * floor(k / 2)) + 2 * (w - 1)
            sl = 0.17 * s * 3.1416 * cos(3.1416 * y + 1.5708 * floor(k / 2))
            sil = min(sil, abs(x - c) / sqrt(1 + sl * sl))
        for m in range(3):
            t = floor(y * 4) + m - 1
            yy = (t + 0.5) / 4
            g = 1 - 2 * ((t + k) % 2)
            cx = b + 0.17 * s * sin(3.1416 * yy + 1.5708 * floor(k / 2))
            px, py = x - cx, y - yy
            px -= 2 * round(px / 2)
            an = 0.95
            u, v = px * g * cos(an) - py * sin(an), py * cos(an) + px * g * sin(an)
            u -= 0.018
            q = u / 0.15
            wd = 0.038 * sin(3.1416 * clamp(q, 0, 1) ** 0.8)
            lf = min(lf, max(abs(v - 0.02 * sin(q * 3)) - wd, max(-u, u - 0.15)))
            bd = min(bd, hypot(px + g * 0.075, py + 0.03) - 0.017)
    return sil, lf, bd
silver = 0.5       # weight of the silver lines
s    = vines()
sm   = (0.006 + 0.008 * silver - s.sil).smoothstep(-0.002, 0.002)
lm   = (-s.leaf).smoothstep(-0.002, 0.003)
rib  = (0.004 - abs(s.leaf + 0.022)).smoothstep(0, 0.004)
bm   = (-s.bud).smoothstep(-0.002, 0.002)
met  = max(sm, max(lm, 0)).threshold(0.5) * (1 - bm.threshold(0.5))
gr   = warp(aniso_noise(scale=(60, 4), octaves=5, gain=0.62, seed=931), amount=0.015, freq=4, seed=932)
soft = fbm(freq=5, octaves=6, seed=933)
wood = mix("#cdb48e", "#e9d9ba", (0.65 * gr + 0.45 * soft - 0.05).clamp())
line_ = max((abs(s.sil - 0.013 - 0.008 * silver)), 0).smoothstep(0.004, 0.001)
wood = mix(wood, "#8a6d4a", max(line_, (0.006 - abs(s.leaf - 0.004)).smoothstep(0, 0.004)) * 0.55)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=934)
pearl = mix("#dfe8e4", "#f0dfe4", fbm(freq=30, octaves=2, seed=935).smoothstep(0.4, 0.6))
material(relief=0.003, tile_size=0.8, base=surface(albedo=mix(mix(wood, mix("#c6cacc", "#e4e6e4", fine), met), pearl, bm), roughness=mix(mix(0.38 + 0.14 * gr, 0.2 + 0.14 * fine, met), 0.12, bm), height=0.5 + 0.08 * gr + 0.18 * met - 0.1 * lm * rib + 0.3 * bm, metallic=met))
