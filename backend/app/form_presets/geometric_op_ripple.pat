# Op art rippling lines, 80 cm across: upright black lines that bend, thicken and thin until the cloth seems to wave
sheen = 0.2   # gloss of the silk
drape = 0.25   # depth of the soft folds
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    x, y = (x + 0.003) % 1, (y + 0.1) % 1
    u = x * 36 + 1.7 * sin(6.28318 * y) + 1.5 * sin(6.28318 * (x + 2 * y)) + 0.9 * sin(6.28318 * (2 * x - y) + 1)
    w = 0.25 + 0.17 * sin(6.28318 * (x + y) + 0.6) * cos(6.28318 * y)
    c = mix("#ebe9e2", "#26272c", smoothstep(w - abs(near(u, 1)), -0.05, 0.05))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=254), amount=0.09, freq=2, octaves=2, seed=255)
rib  = waves(shape="sine", freq=(64, 0))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=256)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=257)
material(relief=0.04, tile_size=0.8, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
