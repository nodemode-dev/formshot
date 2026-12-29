# Darned jumper, 16 cm across: visible mending, a woven patch of mustard and white darning yarn over a hole in marled navy stockinette
fluffy = 0.4       # loose fibres
worn   = 0.4       # knit rubbed thin around the darn
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=32, out="height id ply color thin")
def darn(x, y):
    q = y * 1.25
    h, i, j, p = vee(x, q)
    dx, dy = x - 16, y - 15.5
    r = hypot(dx / 9.5, dy / 8.6) + 0.07 * noise(x, y, 5, 5, 61)
    u, v = x / 0.78, y / 0.78
    a, b = floor(u), floor(v)
    lx = 7.6 + 1.1 * (rnd(b, 1, 17) - 0.5) - 0.045 * dy * dy
    ly = 7.6 + 1.1 * (rnd(a, 2, 17) - 0.5) - 0.045 * dx * dx
    best, me, col, pl = 0.55 * h, 1 + i % 32 + 32 * (j % 40), mix("#33435f", "#6e7c94", 0.5 * rnd(i % 32, j % 40, 23)), p
    over = (a + b) % 2
    f, g = u - a - 0.5, v - b - 0.5
    if abs(dy) < ly + 0.6 and abs(dx) < 8.4:
        z = sqrt(max(1 - (f / 0.44) ** 2, 0)) * (0.62 + 0.3 * cos(3.14159 * g) * (1 if over < 1 else -0.6))
        if z > 0.12 and z + 0.25 > best:
            best, me, col, pl = z + 0.25, 2000 + a, "#d9d0bb", sin(9 * v + 6 * f)
    if abs(dx) < lx + 0.6 and abs(dy) < 7.6:
        z = sqrt(max(1 - (g / 0.44) ** 2, 0)) * (0.62 + 0.3 * cos(3.14159 * f) * (1 if over > 0 else -0.6))
        if z > 0.12 and z + 0.25 > best:
            best, me, col, pl = z + 0.25, 3000 + b, "#c8932f", sin(9 * u + 6 * g)
    return best, me, pl, col, smoothstep(r, 1.35, 0.9)
k    = darn()
r    = tile_random(k.id, seed=876).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=434)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=184)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=54)
yarn = k.color * (1 + 0.5 * worn * k.thin) * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.16, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
