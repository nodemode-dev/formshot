# Robin's eggs in nests, 25 cm across: four sky blue eggs in each round cup of woven twigs and grass
blue = 0.7         # depth of the blue
@pixel(units=24, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 24, j % 24
                cx, cy = i + rnd(u, v, p * 31 + 2522), j + rnd(u, v, p * 31 + 2523)
                th = atan2(cy - 12 * floor(cy / 12) - 6, cx - 12 * floor(cx / 12) - 6) + 1.5708 + 1.1 * (rnd(u, v, p * 31 + 2521) - 0.5)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 3.4
                c = dy * cos(th) - dx * sin(th) - 0.5 * (2 * rnd(u, v, p * 31 + 2525) - 1) * t * t
                w = 0.11 * (1 - t) ** 0.25
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 2526) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 24 * v + 576 * p, t, c / w
    return best, me, tt, aa

@pixel(units=2, out="cup egg id")
def nests(x, y):
    i, j = floor(x) % 2, floor(y) % 2
    dx, dy = x - floor(x) - 0.5, y - floor(y) - 0.5
    d = hypot(dx, dy)
    best, me = 0, 0
    for k in range(4):
        th = 1.5708 * k + 1.2 * rnd(i, j, 2531)
        cx, cy = dx - 0.125 * cos(th), dy - 0.125 * sin(th)
        t = th + 0.7 + rnd(i, j, k + 2532)
        l, a = cx * cos(t) + cy * sin(t), cy * cos(t) - cx * sin(t)
        q = (l / 0.145) ** 2 + (a / (0.112 * (1 - 0.15 * l / 0.145))) ** 2
        if q < 1 and sqrt(1 - q) + 0.1 * k > best:
            best, me = sqrt(1 - q) + 0.1 * k, 1 + k + 4 * i + 8 * j
    bowl = 0.35 + 0.45 * smoothstep(d, 0.2, 0.36) - 0.4 * smoothstep(d, 0.42, 0.62)
    return bowl, best, me
n    = nests()
s    = strands()
r    = tile_random(s.id, seed=2541).value
q    = tile_random(n.id, seed=2542).value
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2543)
twig = ramp(r, [(0, "#4a3726"), (0.4, "#7a5f40"), (0.7, "#a88c5e"), (1, "#cdb684")]) * (0.55 + 0.6 * s.height)
on   = n.egg.smoothstep(0, 0.12)
shell = mix(mix("#a9d3d0", "#4fa8b4", blue), "#8fd0cc", 0.4 * q + 0.2 * fine)
col  = mix(mix("#2f251b", twig, s.height.smoothstep(0.05, 0.2)), shell, on)
material(relief=0.12, tile_size=0.25, base=surface(albedo=col, roughness=mix(0.85, 0.34, on), height=mix(0.75 * n.cup + 0.22 * s.height, 0.3 + 0.36 * n.egg, on)))
