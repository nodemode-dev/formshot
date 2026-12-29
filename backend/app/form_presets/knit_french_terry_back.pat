# Sweatshirt loop back, 5 cm across: inside of a french terry sweatshirt, rows of hanging half-moon loops on fine jersey, heather grey cotton
fluffy = 0.4       # loose fibres
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=24, out="height id ply")
def loops(x, y):
    h, i, j, p = vee(x, y)
    best, me, ply = 0.3 * h, 1 + i % 24 + 24 * (j % 24), p
    for m in range(2):
        c = floor(y / 3) - m
        o = 2 * (c % 2)
        for n in range(3):
            a = floor((x - o) / 4) + n - 1
            w, z0 = a % 6, c % 8
            dx = (x - o - 4 * a - 2 - 0.5 * (rnd(w, z0, 5) - 0.5)) / (1.75 + 0.3 * rnd(w, z0, 4))
            deep = 2.3 + 0.9 * rnd(w, z0, 6)
            dy = y - 3 * c - 0.3
            if abs(dx) < 1.25 and dy > -0.5:
                r = hypot(dx, max(dy, 0) / deep)
                d = abs(r - 0.8) / 0.19
                if d < 1:
                    z = (0.4 + 0.55 * sqrt(1 - d * d)) * (0.6 + 0.4 * smoothstep(dy, -0.2, 0.9))
                    if z > best:
                        best, me, ply = z, 900 + w + 8 * z0, sin(9 * atan2(dy, dx) + 5 * d)
    return best, me, ply
k    = loops()
marl  = mix("#97999d", "#cbc9c6", (0.35 * tile_random(k.id, seed=151).value + 0.65 * fbm(freq=90, octaves=4, gain=0.9, seed=152)).smoothstep(0.25, 0.75))
r    = tile_random(k.id, seed=136).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=326)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=348)
hair = scratches(count=1500, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=530)
yarn = marl * (0.3 + 0.75 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.004, tile_size=0.05, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
