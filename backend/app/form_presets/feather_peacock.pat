# Peacock plumage, 25 cm across: overlapped feathers with blue eyes ringed in bronze and green, barbs combed outwards
@pixel(units=5, out="height id r barb")
def plumes(x, y):
    best, me, rr, bb = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 1.2) + k - 2
        off = 0.5 * (abs(j) % 2)
        for m in range(2):
            i = floor(x - off + 0.5) + m - 0.5 + 0.0
            i = floor(x - off) + m
            dx, dy = x - i - off, y - (j + 0.5) / 1.2
            u, v = (i + 5) % 5, (j + 6) % 6
            dx += 0.06 * (rnd(u, v, 3) - 0.5)
            t = dy / 1.05
            if t > -0.65 and t < 1:
                w = 0.62 * sqrt(max(1 - abs(t - 0.1) ** 2.6 / 1.0, 0))
                e = w - abs(dx) + 0.03 * noise(x, y, 0.05, 0.12, 5)
                if e > 0:
                    h = 0.3 + 0.35 * (t + 0.65) + 0.1 * smoothstep(e, 0, 0.1) + 0.04 * rnd(u, v, 2)
                    if h > best:
                        q = hypot(dx * 1.15, dy - 0.42)
                        best, me, rr = h, 1 + u + 5 * v, q
                        bb = 0.5 + 0.5 * sin(50 * (dy + 0.9 * abs(dx)))
    return best, me, rr, bb
p    = plumes()
r    = tile_random(p.id, seed=2).value
soft = fbm(freq=40, octaves=5, gain=0.8, seed=3)
eye  = ramp(p.r + 0.02 * (soft - 0.5), [(0, "#101a4e"), (0.1, "#16308a"), (0.14, "#1f9ab0"), (0.24, "#2aa79a"), (0.27, "#9a6a2c"), (0.4, "#7d5a28"), (0.43, "#6c8f33"), (0.6, "#2c6b45"), (0.9, "#1d4a3a")])
shine = 0.6        # gloss of the barbs
material(relief=0.018, tile_size=0.25, base=surface(albedo=eye * (0.55 + 0.6 * p.barb) * (0.8 + 0.3 * r), roughness=0.62 - 0.35 * shine * p.barb, height=p.height + 0.04 * p.barb + 0.02 * soft))
