# Flamingo plumage, 40 cm across: loose curling coral pink feathers with hairy ragged ends
pink = 0.6         # depth of the pink
@pixel(units=5, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.8333) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 5, j % 6
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.5 * (rnd(u, v, 921) - 0.5)
            t = (y / 0.8333 - j - 0.5 * rnd(u, v, 922)) / 2.3
            dx -= 1.1 * (rnd(u, v, 923) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.85 * (1 - t ** 1.7) ** 0.5 * smoothstep(t, -0.2, 0.4)
                e = w - abs(dx) - 0.3 * (0.5 + 0.5 * noise(dx, (t * 1.917 - 1.5 * abs(dx)), 0.05, 0.3, 926 + u + 5 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 924)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 5 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(22 * (t * 1.917 - 1.5 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 925 + u + 5 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=931).value
hair = fbm(freq=90, octaves=4, gain=0.85, seed=932)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=933)
col  = ramp(0.45 * p.t + 0.3 * r + 0.25 * soft + 0.12 * p.barb, [(0.15, "#c94f55"), (0.45, "#ee8a84"), (0.7, "#f3b3a8"), (0.95, "#f0d8cf")])
col  = mix("#efd6cc", col, 0.35 + 1.1 * pink * 0.6) * (0.68 + 0.3 * p.barb + 0.12 * hair)
col  = mix(col, "#e8b9ad", (0.05 - abs(p.a)).smoothstep(0, 0.03) * 0.6)
material(relief=0.05, tile_size=0.4, base=surface(albedo=col, roughness=0.78, height=p.height + 0.05 * p.barb + 0.02 * hair))
