# Foulard tie silk, 12 cm across: small neat medallions set half-drop with pin dots between, burgundy, sky and gold on twill silk
sheen = 0.5   # gloss of the silk
drape = 0.35   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=6, out="color")
def drawn(x, y):
    q = floor(x)
    px, py = x - q - 0.5, near(y - 0.5 * (q % 2) - 0.5, 1)
    c = "#5b1f2b"
    m = abs(px) + abs(py)
    r = hypot(px, py)
    c = mix(c, "#d9b566", ink(max(0.33 - m, 0.24 - max(abs(px), abs(py)))))
    c = mix(c, "#22304f", ink(max(0.3 - m, 0.212 - max(abs(px), abs(py)))))
    c = mix(c, "#9fbfd6", ink(bloom(px, py, 0.2, 8, 0.4, 0)))
    c = mix(c, "#5b1f2b", ink(bloom(px, py, 0.14, 8, 0.45, 0.3927)))
    c = mix(c, "#ece2c8", ink(0.05 - r))
    u, v = near(x, 1), near(y - 0.5 * (q % 2) , 1)
    c = mix(c, "#d9b566", ink(0.05 - hypot(near(x, 1), near(y - 0.25, 0.5))))
    c = mix(c, "#9fbfd6", ink(0.022 - hypot(near(x, 1), near(y, 0.5))))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=125), amount=0.09, freq=2, octaves=2, seed=126)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=127)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=128)
material(relief=0.006, tile_size=0.12, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
