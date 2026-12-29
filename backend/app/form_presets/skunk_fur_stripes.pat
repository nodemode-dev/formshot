# Skunk fur, 40 cm across: glossy black hair with one broad white mane running down it
white = 0.5        # width of the white stripe
@pixel(units=24, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 3.0) - k
            u, v = i % 24, j % 8
            t = (y / 3.0 - j - rnd(u, v, 261)) / 2.5
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 262) - 0.6 * (2 * rnd(u, v, 263) - 1) * t * t + 0.08 * sin(6.2832 * (1.5 * t + rnd(u, v, 270)))
                w = 0.45 * (1 - t) ** 0.6 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 264)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 24 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.1, 0.9, me % 97 + 261)

f    = locks()
line = waves(shape="triangle", freq=(1, 0)) + 0.16 * (f.s - 0.5) + 0.1 * (fbm(freq=4, octaves=4, gain=0.5, seed=271) - 0.5) + 0.05 * f.t
mane = (line - 0.86 + 0.35 * white).smoothstep(0, 0.05)
black = ramp(0.5 * f.t + 0.5 * f.s, [(0.1, "#201e1e"), (0.6, "#3a3737"), (1, "#6b6663")])
snow = ramp(0.5 * f.t + 0.5 * f.s, [(0.1, "#9a9284"), (0.5, "#ddd8cc"), (0.9, "#f0ede4")])
material(relief=0.034, tile_size=0.4, base=surface(albedo=mix(black, snow, mane), roughness=0.36 + 0.3 * mane + 0.15 * (1 - f.t), height=0.78 * f.height + 0.16 * f.s + 0.1 * mane))
