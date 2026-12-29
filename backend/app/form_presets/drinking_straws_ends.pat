# Drinking straws, end on, 10 cm across: packed plastic tubes seen from above, thin bright rims round dark holes, striped walls
short = 0.5        # how uneven their lengths are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@helper
def hexa(x, y, n, m):
    best, hu, hv, hx, hy = 9, 0, 0, 0, 0
    for k in range(3):
        j = floor(y * m) + k - 1
        s = x * n - 0.5 * (j % 2)
        px, py = s - floor(s) - 0.5, (y * m - j - 0.5) * 0.866
        if hypot(px, py) < best:
            best, hu, hv, hx, hy = hypot(px, py), floor(s) % n, j % m, px, py
    return 0.5 - max(abs(hx), abs(hx) * 0.5 + abs(hy) * 0.866), hx, hy, hu, hv
@pixel(units=1, out="rim id in_ ang")
def tubes(x, y):
    e, hx, hy, u, v = hexa(x, y, 14, 16)
    hx += 0.05 * (rnd(u, v, 297) - 0.5)
    hy += 0.05 * (rnd(u, v, 306) - 0.5)
    d = hypot(hx, hy)
    return smoothstep(abs(d - 0.42), 0.07, 0.045), 1 + u + 14 * v, smoothstep(d, 0.4, 0.36), 0.5 + 0.5 * sin(atan2(hy, hx) * 6)
p    = tubes()
r    = tile_random(p.id, seed=314).value
hue  = ramp(tile_random(p.id, seed=325).value, [(0, "#dc3f45"), (0.2, "#f0c435"), (0.38, "#4aa3d6"), (0.56, "#62b35c"), (0.72, "#ee7fa6"), (0.86, "#ebe8e2")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=332)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=341)
material(relief=0.09, tile_size=0.1, base=surface(albedo=(mix(mix(hue * 0.16, hue * 0.42, p.ang * 0.5 + 0.3 * soft), mix(hue, "#f0eee8", 0.25 * p.ang), p.rim)) * (1 - 0.4 * vary * tile_random(p.id, seed=349).value),
    roughness=mix(0.6, 0.22 + 0.1 * fine, p.rim), height=(mix(0.12 * (1 - p.in_), 1 - 0.5 * short + 0.5 * short * r, p.rim)) * (0.4 + 1.2 * depth)))
