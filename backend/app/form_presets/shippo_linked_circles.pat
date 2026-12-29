# Shippo, linked circles, 30 cm across: rings that overlap into petals, gold on plum with a small flower in every star, kimono silk
sheen = 0.5   # gloss of the silk
drape = 0.6   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#4b2742"
    px, py = near(x, 1), near(y, 1)
    d = 9
    for X, Y in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        d = min(d, abs(hypot(px - X, py - Y) - 0.7071))
    n = -9
    for X, Y in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        n = max(n, min(0.7071 - hypot(px - X, py - Y), 0.7071 - hypot(px, py)))
    c = mix(c, "#7a3f5f", ink(n - 0.03))
    c = mix(c, "#d9b566", ink(0.022 - d))
    c = mix(c, "#d9b566", ink(min(n - 0.05, 0.007 - min(abs(abs(px) - 0.5), abs(abs(py) - 0.5)))))
    r, a = hypot(px, py), atan2(py, px)
    c = mix(c, "#e9d9b0", ink(bloom(px, py, 0.16, 4, 0.45, 0.7854)))
    c = mix(c, "#b5485a", ink(bloom(px, py, 0.1, 4, 0.45, 0.7854)))
    c = mix(c, "#d9b566", ink(0.028 - r))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=11), amount=0.09, freq=2, octaves=2, seed=12)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=13)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=14)
material(relief=0.015, tile_size=0.3, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
