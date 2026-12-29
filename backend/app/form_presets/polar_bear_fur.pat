# Polar bear fur, 60 cm across: long waving ivory locks that part and cross, honey shadow at the roots
yellow = 0.5       # yellowed by the sun
@pixel(units=16, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.7778) - k
            u, v = i % 16, j % 9
            t = (y / 1.7778 - j - rnd(u, v, 201)) / 2.8
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 202) - 1.0 * (2 * rnd(u, v, 203) - 1) * t * t + 0.2 * sin(6.2832 * (1.5 * t + rnd(u, v, 210)))
                w = 0.65 * (1 - t) ** 0.6 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 204)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 16 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.0929, 0.9, me % 97 + 201)

f    = locks()
r    = tile_random(f.id, seed=211).value
soft = fbm(freq=3, octaves=6, gain=0.55, seed=212)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=213)
ivory = ramp(0.6 * f.t + 0.3 * f.s + 0.15 * r, [(0.05, "#8e7850"), (0.3, "#d3c096"), (0.6, "#ece2c8"), (0.95, "#f0eee6")])
col  = mix(ivory, "#d9bd80", yellow * soft.smoothstep(0.4, 0.75) * 0.6) * (0.78 + 0.26 * f.s)
material(relief=0.045, tile_size=0.6, base=surface(albedo=col, roughness=0.5 + 0.2 * (1 - f.t), height=0.8 * f.height + 0.14 * f.s + 0.03 * fine))
