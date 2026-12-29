# Ocelot print silk, 50 cm across: long open rosettes linked in chains with tawny hearts on pale gold, printed silk twill
sheen = 0.4   # gloss of the silk
drape = 0.5   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=1, out="color")
def drawn(x, y):
    u, v = x + 0.035 * noise(x, y, 0.2, 0.2, 601), y + 0.035 * noise(x, y, 0.2, 0.2, 602)
    d, w = cells(u + v, 2 * v - u, 0.135, 603)
    n = 0.35 * noise(x, y, 0.05, 0.05, 604) + 0.2 * noise(x, y, 0.02, 0.02, 605)
    c = "#dfc48e"
    c = mix(c, "#b57f42", smoothstep(d, 0.03, 0.045))
    r = 0.0085 * (1 + n) - abs(d - 0.026)
    c = mix(c, "#2e2622", ink((r - 0.02 * smoothstep(noise(x, y, 0.09, 0.09, 606), 0.25, 0.5)) * 0.7))
    c = mix(c, "#2e2622", ink((0.011 + 0.008 * n - abs(d - 0.062)) * 0.7 - 0.02 * step(w, 0.6)))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=105), amount=0.09, freq=2, octaves=2, seed=106)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=107)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=108)
material(relief=0.025, tile_size=0.5, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
