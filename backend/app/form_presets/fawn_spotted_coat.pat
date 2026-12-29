# Fawn coat, 40 cm across: loose lines of white spots on warm russet, grizzled hair that parts on the slope
spots = 0.85       # brightness of the spots
@pixel(units=56, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.8667) - k
            u, v = i % 56, j % 30
            t = (y / 1.8667 - j - rnd(u, v, 431)) / 2.6
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 432) - 0.6 * (2 * rnd(u, v, 433) - 1) * t * t
                w = 0.5 * (1 - t) ** 0.6 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 434)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 56 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.25, 0.9, me % 97 + 431)

f    = locks()
@pixel(units=8, out="spot")
def stars(x, y):
    best = 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y * 1.5) + floor(g / 3) - 1
        u, v = i % 8, j % 12
        dx = x - i - 0.5 - 0.22 * (rnd(u, v, 441) - 0.5) - 0.25 * sin(6.2832 * j / 12)
        dy = y - (j + 0.5 + 0.4 * (rnd(u, v, 442) - 0.5)) / 1.5
        r = 0.09 + 0.1 * rnd(u, v, 443)
        best = max(best, smoothstep(hypot(dx, dy * 0.8), r + 0.05, r - 0.03) * (rnd(u, v, 444) > 0.12))
    return best
spot = warp(stars(), by=vec2(0.3 * (f.s - 0.5), f.t - 0.5), amount=0.025)
wide = fbm(freq=2, octaves=5, gain=0.5, seed=445)
rust = ramp(f.t + 0.3 * (f.s - 0.5) + 0.3 * (wide - 0.5), [(0.1, "#7a4826"), (0.5, "#b06f3b"), (0.8, "#cf9860"), (1, "#8a5630")])
col  = mix(rust, "#f0e6d0", spot * spots) * (0.68 + 0.5 * f.s)
material(relief=0.014, tile_size=0.4, base=surface(albedo=col, roughness=0.78, height=0.7 * f.height + 0.2 * f.s))
