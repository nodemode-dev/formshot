# Tortoiseshell cat fur, 30 cm across: black and ginger brindled together in patches, a splash of cream
ginger = 0.5       # share of ginger
@pixel(units=50, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.9231) - k
            u, v = i % 50, j % 26
            t = (y / 1.9231 - j - rnd(u, v, 451)) / 3.0
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 452) - 0.8 * (2 * rnd(u, v, 453) - 1) * t * t
                w = 0.45 * (1 - t) ** 0.55 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 454)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 50 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.18, 0.9, me % 97 + 451)

f    = locks()
pull = vec2(0.5 * (f.s - 0.5), f.t - 0.5)
z1   = warp(fbm(freq=3, octaves=6, gain=0.62, seed=461), by=pull, amount=0.09)
z2   = warp(fbm(freq=3, octaves=4, gain=0.5, seed=462), by=pull, amount=0.07)
mix1 = (z1 + 0.12 * (f.s - 0.5) - 0.62 + 0.24 * ginger).smoothstep(0, 0.04)
red  = ramp(f.t + 0.3 * (f.s - 0.5), [(0.1, "#8d5122"), (0.55, "#cc8440"), (0.9, "#e6b878")])
blk  = ramp(f.t + 0.3 * (f.s - 0.5), [(0.1, "#57483c"), (0.45, "#2e2928"), (0.9, "#453d3a")])
col  = mix(blk, red, mix1)
col  = mix(col, mix("#bfae95", "#efe6d6", f.t), (z2 - 0.6).smoothstep(0, 0.05))
material(relief=0.024, tile_size=0.3, base=surface(albedo=col * (0.7 + 0.45 * f.s), roughness=0.7 + 0.1 * f.t, height=0.75 * f.height + 0.18 * f.s))
