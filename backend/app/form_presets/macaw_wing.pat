# Macaw wing, 40 cm across: scarlet coverts giving way to yellow, green and long blue flight feathers
gloss = 0.5        # gloss of the vanes
@pixel(units=8, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(5):
        j = floor(y / 0.6667) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 8, j % 12
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.12 * (rnd(u, v, 901) - 0.5)
            t = (y / 0.6667 - j - 0.12 * rnd(u, v, 902)) / 3.0
            dx -= 0.0 * (rnd(u, v, 903) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.575 * (1 - t ** 3.0) ** 0.5 * smoothstep(t, -0.2, 0.4)
                e = w - abs(dx) - 0.02 * (0.5 + 0.5 * noise(dx, (t * 2.0 - 0.9 * abs(dx)), 0.05, 0.3, 906 + u + 8 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 904)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 8 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(30 * (t * 2.0 - 0.9 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 905 + u + 8 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=911).value
@pixel(units=1, out="zone")
def bands(x, y):
    return y - floor(y) + 0.02 * noise(x, y, 0.2, 0.2, 912)
z    = bands() + 0.05 * (r - 0.5) - 0.12 * (p.t - 0.7)
hue  = ramp(z, [(0.0, "#b8201c"), (0.4, "#d42f22"), (0.47, "#e8b322"), (0.58, "#efc63a"), (0.63, "#3f8f4a"), (0.68, "#2a6fb8"), (0.84, "#1f4ba0"), (0.885, "#27408f"), (0.91, "#b8201c"), (1.0, "#b8201c")])
shaft = (0.05 - abs(p.a)).smoothstep(0, 0.03)
col  = hue * (0.62 + 0.4 * p.barb + 0.15 * r) * (0.75 + 0.25 * p.e.smoothstep(0, 0.12))
col  = mix(col, "#3a2a2c", shaft * 0.6)
material(relief=0.035, tile_size=0.4, base=surface(albedo=col, roughness=0.62 - 0.35 * gloss * p.barb, height=p.height + 0.03 * p.barb + 0.05 * shaft))
