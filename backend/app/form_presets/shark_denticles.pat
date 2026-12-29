# Shark skin denticles, 3 mm across: under the lens: tooth-hard scales in ranks, each with sharp riblets ending in points
ridges = 0.7       # height of the riblets
@pixel(units=5, out="height id rib t")
def teeth(x, y):
    best, me, rb, tt = 0, 0, 0, 0
    for k in range(3):
        j = floor(y * 6 / 5) - k
        off = 0.5 * (j % 2)
        for g in range(3):
            i = floor(x - off) + g - 1
            u, v = i % 5, j % 6
            dx = x - i - off - 0.5 - 0.08 * (rnd(u, v, 1421) - 0.5)
            t = (y * 6 / 5 - j - 0.1 * rnd(u, v, 1422)) / 1.6
            a = dx / 0.56
            points = 0.86 + 0.14 * cos(a * 6.2832) - 0.22 * abs(a)
            w = 0.56 * sqrt(max(sin(3.14159 * clamp(t * 0.62 + 0.12, 0, 1)), 0))
            if t > 0 and t < points and abs(dx) < w:
                rib = 0.5 + 0.5 * cos(a * 6.2832 * 2)
                z = 0.12 + 0.5 * t + (0.1 + 0.18 * ridges) * rib * smoothstep(t, 0, 0.3) + 0.1 * sqrt(1 - (dx / w) ** 2) + 0.05 * rnd(u, v, 1423)
                if z > best:
                    best, me, rb, tt = z, 1 + u + 5 * v, rib, t
    return best, me, rb, tt
s    = teeth()
r    = tile_random(s.id, seed=1431).value
fine = fbm(freq=60, octaves=5, gain=0.75, seed=1432)
col  = ramp(0.35 * s.rib + 0.3 * s.t + 0.2 * r + 0.2 * fine, [(0.1, "#4f5a63"), (0.45, "#8996a0"), (0.8, "#c9d0d2"), (1, "#e6e8e4")])
col  = mix("#363d44", col, s.height.smoothstep(0.02, 0.2))
material(relief=0.09, tile_size=0.003, base=surface(albedo=col, roughness=0.3 + 0.2 * fine, height=s.height + 0.02 * fine))
