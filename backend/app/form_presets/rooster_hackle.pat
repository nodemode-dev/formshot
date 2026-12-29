# Rooster hackle feathers, 25 cm across: long narrow neck feathers, amber fringes round a black centre stripe, lying like silk
stripe = 0.8       # strength of the black centre
@pixel(units=18, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(4):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 2.5714) - k
            u, v = i % 18, j % 7
            t = (y / 2.5714 - j - rnd(u, v, 1101)) / 2.6
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 1102) - 0.35 * (2 * rnd(u, v, 1103) - 1) * t * t
                w = 0.475 * (1 - t) ** 0.45 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 1104)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 18 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.1056, 0.9, me % 97 + 1101)

f    = locks()
r    = tile_random(f.id, seed=1111).value
q    = tile_random(f.id, seed=1112).value
ridge = curvature(f.height, radius=0.012, strength=12).convex
mid  = ridge.smoothstep(0.35, 0.7) * f.t.smoothstep(0.1, 0.4) * f.t.smoothstep(0.98, 0.8)
gold = ramp(0.45 * f.t + 0.3 * r + 0.25 * f.s, [(0.05, "#8a3412"), (0.4, "#cf6a1c"), (0.7, "#eda63a"), (1, "#f0cf7a")])
col  = mix(gold, "#25211f", mid * stripe * q.smoothstep(0.1, 0.25)) * (0.7 + 0.4 * f.s)
material(relief=0.035, tile_size=0.25, base=surface(albedo=col, roughness=0.4 + 0.2 * f.s, height=0.85 * f.height + 0.08 * f.s))
