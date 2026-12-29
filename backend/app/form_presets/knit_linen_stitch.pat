# Linen stitch knit, 10 cm across: flat woven-looking knit, short yarn bars laid like bricks over the stitches, sand and ink blue
fluffy = 0.25      # loose fibres
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=20, out="height id ply color")
def linen(x, y):
    q = y * 1.2
    j = floor(q)
    b = q - j - 0.5
    s = (j % 2)
    i = floor((x + s) / 2)
    a = (x + s) / 2 - i - 0.5
    bar = sqrt(max(1 - (a / 0.36) ** 4, 0)) * sqrt(max(1 - ((b + 0.7 * a * a) / 0.4) ** 2, 0))
    col = "#2f4668" if floor(j / 2) % 2 > 0.5 else "#d6c39c"
    h, m, n, p = vee(x, q * 0.5 + 0.25)
    if 0.35 + 0.65 * bar > 0.55 * h and bar > 0:
        return 0.35 + 0.65 * bar, 1 + i % 10 + 10 * (j % 24), sin(14 * a + 5 * b), col
    return 0.55 * h, 300 + m % 20 + 20 * (n % 12), p, "#d6c39c" if n % 2 > 0.5 else "#2f4668"
k    = linen()
r    = tile_random(k.id, seed=311).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=837)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=411)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=641)
yarn = k.color * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.008, tile_size=0.1, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
