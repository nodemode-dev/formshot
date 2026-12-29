# Zebra print silk, 60 cm across: forking brush-edged stripes in ink on champagne, long slanting flow over shining silk
sheen = 0.55   # gloss of the silk
drape = 0.8   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=1, out="color")
def drawn(x, y):
    u = x + 0.13 * fbm(x, y, 0.6, 0.6, 591, 3, 0.45)
    v = y + 0.13 * fbm(x, y, 0.6, 0.6, 592, 3, 0.45)
    s = sin(6.28318 * (2 * u + 6 * v)) + 0.9 * sin(6.28318 * (u + 7 * v) + 2 * noise(x, y, 0.3, 0.3, 593)) + 0.25 * noise(x, y, 0.03, 0.02, 594)
    c = "#e4d6bb"
    c = mix(c, "#2b2a33", ink((s - 0.15) * 0.02))
    c = mix(c, "#b59b74", 0.35 * smoothstep(s, -1.6, -2.0))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=329), amount=0.09, freq=2, octaves=2, seed=330)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=331)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=332)
material(relief=0.03, tile_size=0.6, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
