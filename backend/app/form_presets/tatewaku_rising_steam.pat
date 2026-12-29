# Tatewaku, rising steam, 40 cm across: upright wavy lines that swell and close like steam, a chrysanthemum in every swelling, celadon silk
sheen = 0.45   # gloss of the silk
drape = 0.4   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@pixel(units=4, out="color")
def drawn(x, y):
    i = floor(x)
    c = "#a9c0b0"
    b = 9
    for K in range(-1, 3):
        n = i + K
        s = 1 - 2 * (n % 2)
        e = x - n - 0.23 * s * sin(6.28318 * y)
        b = min(b, bend(e, 1.445 * cos(6.28318 * y)))
    c = mix(c, "#6f9380", ink(0.06 - b))
    c = mix(c, "#e9ead8", ink(0.026 - b))
    c = mix(c, "#e9ead8", ink(0.007 - abs(b - 0.085)))
    for K in range(2):
        n = floor(x + 0.0) + K
        m = n - 0.5
        s = 1 - 2 * (n % 2)
        px, py = x - m, near(y - 0.5 + 0.25 * s, 1)
        q = bloom(px, py, 0.24, 12, 0.18, 0)
        c = mix(c, "#e9ead8", ink(q))
        c = mix(c, "#6f9380", ink(min(q - 0.012, 0.008 - abs(near(atan2(py, px) - 0.2618, 0.5236)) * hypot(px, py))))
        c = mix(c, "#c9a14e", ink(0.05 - hypot(px, py)))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=859), amount=0.09, freq=2, octaves=2, seed=860)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=861)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=862)
material(relief=0.02, tile_size=0.4, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
