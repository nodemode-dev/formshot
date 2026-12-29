# Wolf fur, 50 cm across: coarse banded guard hair, black tips over grey and buff, darker along the saddle
saddle = 0.6       # how dark the back is
@pixel(units=28, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 2.0) - k
            u, v = i % 28, j % 14
            t = (y / 2.0 - j - rnd(u, v, 131)) / 3.0
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 132) - 0.9 * (2 * rnd(u, v, 133) - 1) * t * t
                w = 0.5 * (1 - t) ** 0.85 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 134)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 28 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.125, 0.9, me % 97 + 131)

f    = locks()
wide = (waves(shape="sine", freq=(1, 0)) * 0.6 + 0.4 * fbm(freq=3, octaves=5, gain=0.55, seed=141)).smoothstep(0.35, 0.75)
band = ramp(f.t + 0.22 * (f.s - 0.5), [(0.05, "#7a6a56"), (0.3, "#bba98c"), (0.55, "#d8cfbf"), (0.74, "#8d857a"), (0.9, "#3b3734")])
dark = ramp(f.t + 0.3 * (f.s - 0.5), [(0.1, "#8d7c65"), (0.4, "#a79a88"), (0.6, "#4a4542"), (0.9, "#2f2c2b")])
col  = mix(band, dark, wide * saddle) * (0.65 + 0.55 * f.s)
fly  = scratches(count=700, length=(0.03, 0.08), width=0.0012, angle=90, angle_spread=30, curve=0.3, seed=142)
material(relief=0.035, tile_size=0.5, base=surface(albedo=mix(col, "#e6dfd0", fly * 0.3), roughness=0.8, height=0.75 * f.height + 0.2 * f.s + 0.05 * fly))
