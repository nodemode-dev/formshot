# Laced hen feathers, 25 cm across: round white feathers each drawn with an even black border
lace = 0.5         # width of the black border
@pixel(units=6, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.75) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 6, j % 8
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.06 * (rnd(u, v, 1121) - 0.5)
            t = (y / 0.75 - j - 0.06 * rnd(u, v, 1122)) / 1.8
            dx -= 0.0 * (rnd(u, v, 1123) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.71 * (1 - t ** 2.3) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.012 * (0.5 + 0.5 * noise(dx, (t * 1.35 - 0.7 * abs(dx)), 0.05, 0.3, 1126 + u + 6 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 1124)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 6 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(40 * (t * 1.35 - 0.7 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 1125 + u + 6 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=1131).value
line = (0.03 + 0.1 * lace - p.e).smoothstep(0, 0.012) * p.t.smoothstep(0.3, 0.45)
white = mix("#d3cec3", "#f0ede5", 0.5 * p.barb + 0.4 * r)
shaft = (0.03 - abs(p.a)).smoothstep(0, 0.02)
col  = mix(mix(white, "#c2b69f", shaft), mix("#232526", "#33473f", p.barb), line)
material(relief=0.03, tile_size=0.25, base=surface(albedo=col * (0.8 + 0.2 * p.barb), roughness=0.68 - 0.3 * line, height=p.height + 0.025 * p.barb + 0.02 * shaft))
