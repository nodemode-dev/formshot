# Crocodile leather, 30 cm across: squared belly scales in glossy black, deep even furrows, scales shrinking to the sides
gloss = 0.7        # polish of the scales
@pixel(units=1, out="height id edge")
def belly(x, y):
    yy = y * 11 + 0.16 * noise(x, y, 0.09, 0.09, 3)
    j = floor(yy)
    b = yy - j
    xx = x + 0.035 * sin(6.2832 * 2 * x) / 1.6
    u = xx * 12 + 0.5 * rnd(j % 11, 1, 4) + 0.18 * noise(x, y, 0.07, 0.07, 5)
    i = floor(u)
    a = u - i
    n = (i + 24) % 12
    e = -box(a - 0.5, b - 0.5, 0.44, 0.44, 0.24)
    return smoothstep(e, -0.02, 0.2) * (0.94 + 0.06 * rnd(n, j % 11, 6)), 1 + n + 12 * ((j + 11) % 11), e
s    = belly()
r    = tile_random(s.id, seed=2).value
fine = fbm(freq=60, octaves=6, gain=0.75, seed=3)
wrin = scratches(count=700, length=(0.01, 0.05), width=0.0009, angle=90, angle_spread=40, curve=0.4, seed=4)
on   = s.height.smoothstep(0.2, 0.7)
col  = mix("#0f0e0e", mix("#1d1b1b", "#343131", 0.5 * r + 0.5 * fine), on)
material(relief=0.018, tile_size=0.3, base=surface(albedo=col, roughness=mix(0.62, 0.3 - 0.2 * gloss + 0.12 * fine, on), height=0.9 * s.height + 0.02 * fine - 0.04 * wrin * on))
