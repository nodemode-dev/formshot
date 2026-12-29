# Cardboard tubes, end on, 50 cm across: rolled brown paper cores of many sizes stacked, layered walls, dark insides, scuffed rims
wall_ = 0.5        # wall thickness
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="rim id depth_ ply")
def tubes(x, y):
    best, me, r1, px, py = 9, 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x * 7) + m - 2, floor(y * 7) + n - 2
            u, v = i % 7, j % 7
            for k in range(2):
                big = 0.52 - 0.08 * rnd(u, v, 456) if k == 0 else 0.13 + 0.05 * rnd(u, v, 464)
                cx, cy = i + 0.5 + 0.1 * (rnd(u, v, 5) - 0.5), j + 0.5 + 0.1 * (rnd(u, v, 6) - 0.5)
                if k == 1:
                    cx, cy = i + 1.0, j + 1.0
                dx, dy = x * 7 - cx, y * 7 - cy
                d = hypot(dx, dy) - big
                if d < best:
                    best, me, r1, px, py = d, 1 + u + 7 * v + 49 * k, big, dx, dy
    w = (0.045 + 0.075 * wall_) * (0.6 + 0.4 * r1 / 0.5)
    rm = smoothstep(best, 0.0, -0.012) * smoothstep(best, -w - 0.006, -w + 0.006)
    an = atan2(py, px) / 6.2832
    l = (best + an * 0.012) / 0.022
    return rm, me, smoothstep(best, -w, -w - 0.2), 0.5 + 0.5 * cos(6.2832 * l)
p    = tubes()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=475)
r    = tile_random(p.id, seed=482).value
material(relief=0.1, tile_size=0.5, base=surface(albedo=(mix(mix("#6d4d2e", "#33251a", p.depth_), mix("#a67c4e", "#d8b483", 0.35 * r + 0.3 * p.ply + 0.35 * fine), p.rim)) * (1 - 0.4 * vary * tile_random(p.id, seed=491).value),
    roughness=0.9, height=(mix(0.3 - 0.3 * p.depth_, 0.72 + 0.26 * r + 0.02 * p.ply, p.rim)) * (0.4 + 1.2 * depth)))
