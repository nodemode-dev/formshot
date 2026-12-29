# Guinea fowl feathers, 12 cm across: slate feathers sown with rows of round white pearls, fine lines between
pearls = 0.95      # whiteness of the dots
@pixel(units=5, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.8333) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 5, j % 6
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.15 * (rnd(u, v, 881) - 0.5)
            t = (y / 0.8333 - j - 0.15 * rnd(u, v, 882)) / 1.8
            dx -= 0.0 * (rnd(u, v, 883) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.75 * (1 - t ** 2.6) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.03 * (0.5 + 0.5 * noise(dx, (t * 1.5 - 0.7 * abs(dx)), 0.05, 0.3, 886 + u + 5 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 884)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 5 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(60 * (t * 1.5 - 0.7 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 885 + u + 5 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=891).value
@pixel(units=1, out="dot ring")
def spots(x, y, a=p.a, t=p.t, m=p.id):
    u, v = a * 3.2, t * 9.5 - 0.9 * abs(a)
    j = floor(v)
    uu = u + 0.5 * (j % 2)
    d = hypot((uu - floor(uu) - 0.5) * 1.0, v - j - 0.5)
    return smoothstep(d, 0.29, 0.22), smoothstep(abs(d - 0.37), 0.07, 0.02)
s    = spots()
fine = fbm(freq=80, octaves=4, gain=0.85, seed=892)
grey = mix("#34343b", "#64636b", 0.45 * p.barb + 0.3 * r + 0.25 * fine)
col  = mix(mix(grey, "#26262b", s.ring * 0.8), "#f0ede6", s.dot * pearls * p.e.smoothstep(0, 0.04))
material(relief=0.03, tile_size=0.12, base=surface(albedo=col, roughness=0.62 - 0.15 * p.barb, height=p.height + 0.03 * p.barb))
