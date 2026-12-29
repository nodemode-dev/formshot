# Hummingbird throat, 2 cm across: glittering discs of ruby and magenta that flash to green or go dark as they tilt
flash = 0.6        # how many catch the light
@pixel(units=11, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.7857) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 11, j % 14
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.1 * (rnd(u, v, 1061) - 0.5)
            t = (y / 0.7857 - j - 0.1 * rnd(u, v, 1062)) / 1.8
            dx -= 0.0 * (rnd(u, v, 1063) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.6 * (1 - t ** 2.6) ** 0.5 * smoothstep(t, -0.2, 0.4)
                e = w - abs(dx) - 0.015 * (0.5 + 0.5 * noise(dx, (t * 1.414 - 0.3 * abs(dx)), 0.05, 0.3, 1066 + u + 11 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 1064)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 11 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(44 * (t * 1.414 - 0.3 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 1065 + u + 11 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=1071).value
tilt = fbm(freq=2, octaves=3, gain=0.5, seed=1072) + 0.35 * (r - 0.5)
hue  = ramp(tilt, [(0.25, "#7a1038"), (0.42, "#e01f5a"), (0.55, "#f0447a"), (0.66, "#ef8a3a"), (0.76, "#5fc06a")])
lit  = (tile_random(p.id, seed=1073).value - 0.55 + 0.8 * flash).smoothstep(0, 0.2)
col  = mix(mix("#3a1a2c", hue, 0.25), hue, lit) * (0.7 + 0.4 * p.barb)
col  = mix(col, "#251a22", (0.07 - p.e).smoothstep(0, 0.05) * 0.7)
material(relief=0.035, tile_size=0.02, base=surface(albedo=col, roughness=0.3 + 0.35 * (1 - lit) - 0.1 * p.barb, height=p.height + 0.03 * p.barb))
