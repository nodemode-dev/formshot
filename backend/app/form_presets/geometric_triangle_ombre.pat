# Triangle mosaic print, 70 cm across: small equal triangles drifting from blush through plum to midnight, each a shade of its own
sheen = 0.35   # gloss of the silk
drape = 0.5   # depth of the soft folds
@pixel(units=14, out="color")
def drawn(x, y):
    x, y = (x + 0.3) % 14, (y + 0.4) % 14
    Y = y * 0.98974
    a, b = x - Y * 0.57735, Y * 1.154701
    i, j = floor(a), floor(b)
    s = step(1, a - i + b - j)
    cx, cy = i + 0.5 * j + 0.5 + 0.25 * s * 2, (j + 0.33 + 0.33 * s) / 1.154701 / 0.98974
    n = 0.5 + 0.5 * sin(6.28318 * (cy / 14)) * 0.8 + 0.16 * sin(6.28318 * cx / 14)
    q = rnd(cx % 14, floor(cy + 0.01) % 14, 691 + s * 3 + (j % 2) * 7)
    t = clamp(n + 0.5 * (q - 0.5), 0, 1)
    c = mix("#ecc9ba", "#b5607a", smoothstep(t, 0, 0.4))
    c = mix(c, "#5a3a6b", smoothstep(t, 0.35, 0.7))
    c = mix(c, "#262c4c", smoothstep(t, 0.65, 1.0))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=107), amount=0.09, freq=2, octaves=2, seed=108)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=109)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=110)
material(relief=0.035, tile_size=0.7, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
