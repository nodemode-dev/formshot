# Snakeskin print silk, 35 cm across: soft diamond scales with chained saddle blotches in ash, rose and charcoal on smooth silk
sheen = 0.5   # gloss of the silk
drape = 0.6   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=24, out="color")
def drawn(x, y):
    u, v = x + y * 0.5, x - y * 0.5
    i, j = floor(u), floor(v)
    f, g = u - i - 0.5, v - j - 0.5
    cx, cy = (i + j + 1) / 2, (i - j)
    b = cos(6.28318 * cx / 12) * 0.55 + cos(6.28318 * cy / 12) * 0.75 + 0.5 * noise(cx % 24, cy % 24, 5, 5, 581)
    e = max(abs(f), abs(g))
    c = "#cfc4ba"
    if b > 0.25:
        c = "#a8767a"
    if b > 0.55:
        c = "#48434a"
    if b < -0.75:
        c = "#8f8a86"
    c = mix(c, "#ebe4d8", 0.35 * smoothstep(f + g, -0.1, -0.8))
    c = mix(c, "#37333a", ink((0.05 - (0.5 - e)) * 0.7))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=101), amount=0.09, freq=2, octaves=2, seed=102)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=103)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=104)
material(relief=0.0175, tile_size=0.35, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
