# Ribbon-threaded eyelet knit, 16 cm across: rows of round eyelets with a satin ribbon drawn over and under, dove grey baby knit and rose ribbon
fluffy = 0.3       # loose fibres
shine  = 0.5       # gloss of the ribbon
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=24, out="height id ply sat")
def eyelets(x, y):
    q = y * 1.3333
    b = (q % 16) - 8
    i4 = floor(x / 3)
    a = x - 3 * i4 - 1.5
    side = i4 % 2
    r = hypot(a / 0.72, b * 0.75 / 1.15)
    u, v = x, q
    if r < 2.2:
        s = (sqrt(max(r * r - 1, 0)) / max(r, 0.001) - 1) * smoothstep(r, 2.2, 1.2)
        u, v = u + a * s, v + b * s
    h, i, j, p = vee(u, v)
    h = h * smoothstep(r, 0.95, 1.15) + 0.0
    c = (x % 6) - 3.0
    top = 0.5 + 0.5 * cos(6.2832 * (x - 3) / 6)
    w = 1.0 + 0.1 * noise(x, y, 3, 3, 21)
    if abs(b * 0.75) < w:
        z = 0.15 + 0.95 * smoothstep(top, 0.1, 0.75) + 0.08 * sin(14 * b * 0.75 / w) * 0.3
        if z > 0.42 + 0.35 * h or r < 1:
            return z, 2000 + floor(x / 6), 0, 1
    return 0.4 + 0.5 * h * smoothstep(r, 0.95, 1.15) - 0.4 * (r < 1), 1 + i % 24 + 24 * (j % 32), p, 0
k    = eyelets()
rib_ = aniso_noise(scale=(200, 3), octaves=3, gain=0.6, seed=91)
silk = mix("#b0586f", "#e0a0ac", (0.6 * k.height + 0.4 * rib_).clamp())
r    = tile_random(k.id, seed=413).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=207)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=57)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=147)
yarn = "#b9b8b4" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.013, tile_size=0.16, base=surface(albedo=mix(mix(yarn, "#e0d8c8", hair * fluffy * 0.45), silk, k.sat), roughness=0.93 - k.sat * (0.2 + 0.4 * shine) - 0.06 * k.height + 0.05 * fuzz, height=0.75 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
