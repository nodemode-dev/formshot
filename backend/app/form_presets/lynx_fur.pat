# Lynx fur, 45 cm across: soft blurred spots in deep silvery buff hair with frosted tips
frost = 0.6        # white tips
@pixel(units=44, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(5):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.6923) - k
            u, v = i % 44, j % 26
            t = (y / 1.6923 - j - rnd(u, v, 111)) / 3.4
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 112) - 1.0 * (2 * rnd(u, v, 113) - 1) * t * t
                w = 0.55 * (1 - t) ** 0.5 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 114)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 44 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.22, 0.9, me % 97 + 111)

f    = locks()
pull = vec2(0.4 * (f.s - 0.5), f.t - 0.5)
spot = scatter(count=70, evenness=0.75, size=0.04, scale=(0.4, 1), aspect=0.5, outline="natural", softness=0.8, seed=121).height
mark = warp(spot, by=pull, amount=0.025).smoothstep(0.1, 0.5)
soft = fbm(freq=2, octaves=5, gain=0.55, seed=122)
buff = mix("#a58a6a", "#c9b496", soft.smoothstep(0.3, 0.7)) * (0.55 + 0.7 * f.s)
col  = mix(buff, "#463529", mark * 0.85)
col  = mix(col, "#efe9de", f.t.smoothstep(0.55, 0.95) * frost * (1 - 0.6 * mark))
material(relief=0.03, tile_size=0.45, base=surface(albedo=col, roughness=0.88, height=0.75 * f.height + 0.15 * f.s))
