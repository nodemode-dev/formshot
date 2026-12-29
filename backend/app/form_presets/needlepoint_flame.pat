# Needlepoint, flame stitch, 30 cm across: upright wool stitches stepped into tall flame waves, seven shades from plum through rose to straw
woolly = 0.5   # fluff of the yarn
faded = 0.2   # colours gone soft
@pixel(units=48, out="color up lit")
def drawn(x, y):
    x, y = (x + 0.5) % 48, (y + 0.4) % 48
    i = floor(x)
    f = x - i - 0.5
    z = i % 24
    p1 = 12 - abs(z - 12)
    s = 1.5 * p1 - 0.6 * step(6, p1) * (p1 - 6) + 3 * step(9, p1)
    s = floor(s / 1.5 + 0.5) * 1.5
    v = y + s
    j = floor(v / 3)
    g = v / 3 - j - 0.5
    n = j % 8
    c = "#4a2340"
    if n == 1:
        c = "#6f2f4f"
    if n == 2:
        c = "#9c4258"
    if n == 3:
        c = "#c4666a"
    if n == 4:
        c = "#dd9a86"
    if n == 5:
        c = "#ecc9a0"
    if n == 6:
        c = "#efe4c4"
    if n == 7:
        c = "#5f7d78"
    k = rnd(i, j % 16, 741)
    w = sqrt(max(1 - (f / 0.52) ** 2, 0))
    up = w * (0.55 + 0.45 * sqrt(max(1 - (g / 0.51) ** 2, 0)))
    lit = 0.25 + 0.5 * w + 0.4 * (k - 0.5) + 0.25 * noise(x, y, 0.16, 3, 742)
    return c, up, lit
p    = drawn()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=316)
hair = aniso_noise(scale=(260, 40), octaves=3, gain=0.85, seed=317)
soft = fbm(freq=5, octaves=5, gain=0.55, seed=318)
col  = mix(p.color, "#b9ab96", faded * (0.3 + 0.7 * soft)) * (0.5 + 0.5 * p.lit + 0.2 * hair + woolly * 0.2 * (fuzz - 0.4))
material(relief=0.0032, tile_size=0.3, base=surface(albedo=col, roughness=0.86 + 0.1 * (fuzz - 0.5), height=0.75 * p.up + 0.12 * hair + woolly * 0.12 * fuzz + 0.15 * soft))
