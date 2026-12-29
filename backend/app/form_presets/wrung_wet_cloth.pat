# Twisted wrung cloth, 30 cm across: wet towels twisted into thick ropes lying side by side, deep spiral folds, damp sea green
wet = 0.5          # how wet it is
@pixel(units=4, out="h_ id g")
def tw(x, y):
    v = y + 0.05 * sin(6.2832 * x / 4 + 2)
    j = floor(v)
    b = v - j - 0.5
    c = b / 0.51
    z = sqrt(max(1 - c * c, 0))
    a = asin(max(min(c, 1), -1))
    s = 1 - 2 * (j % 2)
    u = x + s * 0.5 * a + 0.09 * noise(x, y, 0.7, 0.7, 991)
    g = 0
    for k in range(3):
        g = max(g, (1 - 0.2 * k) * abs(sin(3.1416 * (u * (2 + 1.5 * k) / 1 + 0.31 * k + 0.5 * j))) ** 0.6)
    return z * (0.7 + 0.3 * g), 1 + j % 4, g
p    = tw()
gx, gy = aniso_noise(scale=(260, 50), octaves=3, gain=0.8, seed=615), aniso_noise(scale=(50, 260), octaves=3, gain=0.8, seed=307)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=49)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=348)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
loop = worley(scale=150, jitter=0.7, seed=276)
body = mix("#1f5f58", "#74b3a4", (0.5 * p.g + 0.3 * yarn + 0.3 * (1 - loop.f1)).clamp()) * (0.35 + 0.65 * p.h_.smoothstep(0, 0.6))
body = body * (1 - 0.3 * wet * soft.smoothstep(0.4, 0.7))
material(relief=0.06, tile_size=0.3, base=surface(albedo=body, roughness=0.86 - 0.45 * wet * soft.smoothstep(0.4, 0.7), height=p.h_ + 0.05 * (1 - loop.f1) * p.h_ + 0.02 * yarn))
