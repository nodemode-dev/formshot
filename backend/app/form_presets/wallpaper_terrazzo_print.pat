# Terrazzo print wallpaper, 50 cm across: sharp flat chips in blush, teal, ochre and charcoal scattered over off-white, printed not stone
aged = 0.2   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#e9e5dc"
    for S, G, T, Q in ((0.1, 0.012, 0.42, 161), (0.045, 0.007, 0.62, 171), (0.02, 0.0035, 0.7, 181)):
        d, w = cells(x, y, S, Q)
        k = fract(w * 37)
        K = "#d9a08c"
        if k > 0.3:
            K = "#3f7a78"
        if k > 0.5:
            K = "#d9a94c"
        if k > 0.7:
            K = "#43464c"
        if k > 0.86:
            K = "#b9c2bd"
        c = mix(c, "#e9e5dc", ink(d - 0.3 * G - 0.5 * step(w, T)))
        c = mix(c, K, ink(d - G - 0.5 * step(w, T)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=831)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=832)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=833), amount=0.04, freq=4, seed=834)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=835).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0025, tile_size=0.5, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.6 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
