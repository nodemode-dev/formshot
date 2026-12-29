# Red fox fur, 40 cm across: silky russet locks sweeping sideways, cream underfur, white and dark brown drifts
white = 0.5        # how much runs to white
@pixel(units=26, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 2.8889) - k
            u, v = i % 26, j % 9
            t = (y / 2.8889 - j - rnd(u, v, 151)) / 2.7
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 152) - 1.3 * (2 * rnd(u, v, 153) - 1) * t * t + 0.12 * sin(6.2832 * (1.5 * t + rnd(u, v, 160)))
                w = 0.6 * (1 - t) ** 0.7 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 154)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 26 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.1091, 0.9, me % 97 + 151)

f0   = locks()
bend = fbm(freq=2, octaves=2, gain=0.4, seed=161)
push = vec2(bend - 0.5, 0.3 * (bend - 0.5))
ht   = warp(f0.height, by=push, amount=0.35)
t    = warp(f0.t, by=push, amount=0.35)
s    = warp(f0.s, by=push, amount=0.35)
zone = fbm(freq=2, octaves=5, gain=0.5, seed=162) + 0.18 * (s - 0.5) + 0.1 * (t - 0.5)
fox  = ramp(t + 0.3 * (s - 0.5), [(0.0, "#d9b083"), (0.3, "#c9682a"), (0.65, "#d9803a"), (1, "#a34a1a")])
col  = mix(fox, mix("#cbbfae", "#f2ede2", t), (zone - 0.74 + 0.3 * white).smoothstep(0, 0.06))
col  = mix(col, "#4a3026", (0.36 - zone).smoothstep(0, 0.05) * 0.85)
material(relief=0.03, tile_size=0.4, base=surface(albedo=col * (0.6 + 0.6 * s), roughness=0.62 + 0.15 * t, height=0.75 * ht + 0.2 * s))
