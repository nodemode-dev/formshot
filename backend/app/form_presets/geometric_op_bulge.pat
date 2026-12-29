# Op art bulging squares, 80 cm across: black and white chequers swelling into four balls, the flat print seems to rise
sheen = 0.25   # gloss of the silk
drape = 0.3   # depth of the soft folds
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color")
def drawn(x, y):
    x, y = (x + 0.25) % 2, (y + 0.27) % 2
    px, py = near(x - 0.5, 1), near(y - 0.5, 1)
    r = hypot(px, py)
    s = clamp(r / 0.46, 0, 1)
    z = s * (0.42 + 0.58 * s ** 1.6) / max(s, 0.001)
    u, v = x - px + px * z, y - py + py * z
    w = sin(31.41593 * u) * sin(31.41593 * v)
    c = mix("#ebe8e0", "#25262a", smoothstep(w, -0.5 * z * texel * 31, 0.5 * z * texel * 31))
    c = mix(c, "#7f8288", 0.25 * smoothstep(s, 0.75, 1.0) * step(s, 0.999))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=898), amount=0.09, freq=2, octaves=2, seed=899)
rib  = waves(shape="sine", freq=(64, 0))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=900)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=901)
material(relief=0.04, tile_size=0.8, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
