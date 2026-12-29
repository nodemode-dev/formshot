# Golden pheasant cape, 20 cm across: square-cut orange feathers with double blue-black bars that line up in rings
bars = 0.9         # strength of the bars
@pixel(units=7, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(5):
        j = floor(y / 0.7) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 7, j % 10
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.05 * (rnd(u, v, 861) - 0.5)
            t = (y / 0.7 - j - 0.05 * rnd(u, v, 862)) / 3.2
            dx -= 0.0 * (rnd(u, v, 863) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.65 * (1 - t ** 5) ** 0.5 * smoothstep(t, -0.2, 0.4)
                e = w - abs(dx) - 0.015 * (0.5 + 0.5 * noise(dx, (t * 2.24 - 0.1 * abs(dx)), 0.05, 0.3, 866 + u + 7 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 864)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 7 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(30 * (t * 2.24 - 0.1 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 865 + u + 7 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=871).value
b1   = (0.028 - abs(p.t - 0.955)).smoothstep(0, 0.008)
b2   = (0.024 - abs(p.t - 0.81)).smoothstep(0, 0.008)
silk = 0.5 + 0.5 * sin(p.a * 40)
gold = ramp(0.4 * silk + 0.35 * r + 0.3 * p.t, [(0.1, "#b5561a"), (0.5, "#e2842a"), (0.9, "#f0b651")])
col  = mix(gold, "#22263f", max(b1, b2) * bars) * (0.75 + 0.3 * silk)
material(relief=0.03, tile_size=0.2, base=surface(albedo=col, roughness=0.5 - 0.2 * silk, height=p.height + 0.03 * silk))
