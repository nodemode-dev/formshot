# Ostrich plumes, 50 cm across: huge drooping white plumes with long soft barbs that curl over at the rim
droop = 0.6        # how far the barbs hang
@pixel(units=4, out="height id barb a t")
def plume(x, y):
    best, me, br, aa, tt = 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 1.5) - k
        for g in range(5):
            i = floor(x) + g - 2
            u, v = i % 4, j % 6
            t = (y * 1.5 - j - 0.5 * rnd(u, v, 1001)) / 2.6
            if t > 0 and t < 1.1:
                c = x - i - 0.5 * (v % 2) - 0.25 - 0.4 * rnd(u, v, 1002) - 0.55 * (rnd(u, v, 1003) - 0.5) * sin(2.4 * t)
                s = abs(c)
                f = t * 3.2 - (0.55 + droop) * s * (1 + 1.4 * s)
                h = 0.5 + 0.5 * noise(f, s, 0.045, 0.7, 1004 + u + 4 * v + 30 * (c > 0))
                w = (0.68 * sqrt(max(1 - (t / 1.1) ** 3, 0)) * smoothstep(t, -0.1, 0.35)) * (0.82 + 0.4 * (h - 0.5))
                if s < w:
                    z = 0.12 + 0.4 * t + 0.28 * (1 - (s / w) ** 2) + 0.12 * h + 0.1 * rnd(u, v, 1005)
                    if z > best:
                        best, me, br, aa, tt = z, 1 + u + 4 * v, h, c, t
    return best, me, br, aa, tt
p    = plume()
r    = tile_random(p.id, seed=1011).value
fine = fbm(freq=120, octaves=4, gain=0.95, seed=1012)
col  = ramp(0.55 * p.height + 0.35 * p.barb + 0.1 * r, [(0.15, "#8d857b"), (0.4, "#c9c2b6"), (0.65, "#e8e3d9"), (0.9, "#f0eee8")])
quill = (0.025 - abs(p.a)).smoothstep(0, 0.012)
material(relief=0.07, tile_size=0.5, base=surface(albedo=mix(col * (0.82 + 0.22 * fine), "#cdbb98", quill * 0.8), roughness=0.88, height=p.height + 0.07 * p.barb * (0.5 + fine) + 0.03 * quill))
