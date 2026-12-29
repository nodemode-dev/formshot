# Corrugated rib knit, 16 cm across: two-colour cuff, bright knit columns that change tone by rows over dark purl furrows, fair isle edging
fluffy = 0.3       # loose fibres
tone = ["#e3cf9a", "#d9a55c", "#c56f45", "#9c3d3c", "#c56f45", "#d9a55c"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@helper
def purl(x, y):
    i = floor(x)
    b = y - 0.13 * cos(6.2832 * x)
    j = floor(b)
    f = b - j - 0.5
    return sqrt(max(1 - (f / 0.5) ** 2, 0)) * (0.62 + 0.38 * cos(6.2832 * (x - i - 0.5))), i, j, sin(6.2832 * (2 * x + 0.9 * f))
@pixel(units=24, out="height id ply color up")
def rib(x, y):
    x, y = (x + 0.5) % 24, (y + 2.3) % 24
    q = y * 1.25
    if x % 4 < 2.1:
        h, i, j, p = vee(x, q)
        return h, 1 + i % 24 + 24 * (j % 30), p, tone[floor((j % 30) / 5)], sqrt(max(1 - ((x % 4 - 1) / 1.35) ** 2, 0))
    h, i, j, p = purl(x, q)
    return 0.8 * h, 900 + i % 24 + 24 * (j % 30), p, "#2f4450" if floor((j % 30) / 15) < 1 else "#4c6a63", 0.0
k    = rib()
r    = tile_random(k.id, seed=499).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=537)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=223)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=77)
yarn = k.color * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.016, tile_size=0.16, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.5 * k.height + 0.5 * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
