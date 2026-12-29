# Starling plumage, 8 cm across: narrow oily black feathers glossed purple and green, tipped with cream arrowheads
spangles = 0.9     # brightness of the tips
@pixel(units=13, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 1.0833) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 13, j % 12
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.3 * (rnd(u, v, 1081) - 0.5)
            t = (y / 1.0833 - j - 0.3 * rnd(u, v, 1082)) / 2.7
            dx -= 0.0 * (rnd(u, v, 1083) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.5 * (1 - t ** 1.25) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.03 * (0.5 + 0.5 * noise(dx, (t * 2.925 - 1.4 * abs(dx)), 0.05, 0.3, 1086 + u + 13 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 1084)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 13 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(24 * (t * 2.925 - 1.4 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 1085 + u + 13 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=1091).value
zone = fbm(freq=2, octaves=3, gain=0.5, seed=1092) + 0.3 * (r - 0.5)
oil  = ramp(zone, [(0.25, "#4b2f78"), (0.42, "#3a3a90"), (0.55, "#1f6b6b"), (0.7, "#2f7f4a"), (0.8, "#6a5a2c")])
dark = mix("#232329", oil, 0.3 + 0.55 * p.barb)
tip  = (p.t + 0.12 * abs(p.a) - 0.875).smoothstep(0, 0.02)
col  = mix(dark * (0.75 + 0.4 * r), mix("#d9b98a", "#f0e2c4", r), tip * spangles)
material(relief=0.03, tile_size=0.08, base=surface(albedo=col, roughness=0.24 + 0.2 * (1 - p.barb) + 0.35 * tip, height=p.height + 0.03 * p.barb))
