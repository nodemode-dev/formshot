# Penguin feathers, 10 cm across: stiff little lance feathers packed like scales, blue-black running into white
wet = 0.5          # wet shine
@pixel(units=20, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.8333) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 20, j % 24
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.3 * (rnd(u, v, 1041) - 0.5)
            t = (y / 0.8333 - j - 0.3 * rnd(u, v, 1042)) / 2.6
            dx -= 0.0 * (rnd(u, v, 1043) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.475 * (1 - t ** 1.5) ** 0.5 * smoothstep(t, -0.2, 0.4)
                e = w - abs(dx) - 0.03 * (0.5 + 0.5 * noise(dx, (t * 2.167 - 1.2 * abs(dx)), 0.05, 0.3, 1046 + u + 20 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 1044)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 20 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(20 * (t * 2.167 - 1.2 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 1045 + u + 20 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=1051).value
side = waves(shape="triangle", freq=(1, 0)) + 0.1 * (fbm(freq=3, octaves=4, gain=0.5, seed=1052) - 0.5) + 0.07 * (r - 0.5)
on   = side.smoothstep(0.68, 0.72)
gold = side.smoothstep(0.6, 0.68) * (1 - on)
dark = mix("#25282f", mix("#4a5866", "#7a8da0", r), p.t.smoothstep(0.65, 1) * 0.8)
snow = mix("#cfcdc6", "#f0eee7", 0.6 * r + 0.4 * p.barb)
col  = mix(mix(dark, "#e0a63c", gold * 0.75), snow, on) * (0.8 + 0.2 * p.e.smoothstep(0, 0.1))
material(relief=0.03, tile_size=0.1, base=surface(albedo=col, roughness=0.6 - 0.35 * wet * p.t, height=p.height + 0.03 * p.barb))
