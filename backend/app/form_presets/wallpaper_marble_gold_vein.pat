# Marble print wallpaper, gold veins, 1.2 m across: printed white marble with drifting grey clouds and thin torn veins of gold foil
aged = 0.15   # yellowed and faded
tooth = 0.25   # grain of the paper
@pixel(units=1, out="color gold")
def drawn(x, y):
    u = x + 0.16 * fbm(x, y, 0.6, 0.6, 191, 5)
    v = y + 0.16 * fbm(x, y, 0.6, 0.6, 192, 5)
    n = fbm(u, v, 0.7, 0.5, 193, 6, 0.5)
    m = fbm(u, v, 0.34, 0.5, 194, 6, 0.55)
    c = mix("#e9e7e2", "#b9bcbf", smoothstep(abs(n), 0.16, 0.0) * 0.8)
    c = mix(c, "#8e9398", 0.55 * smoothstep(abs(n + 0.04 * m), 0.022, 0.0))
    c = mix(c, "#a5a9ac", 0.5 * smoothstep(abs(m), 0.014, 0.0))
    w = 0.022 * smoothstep(fbm(x, y, 0.3, 0.3, 195, 4), -0.25, 0.4)
    g = smoothstep(abs(n - 0.09), w, 0.55 * w) * step(0.002, w)
    g = max(g, smoothstep(abs(m - 0.17), 0.7 * w, 0.3 * w) * step(0.004, w))
    g = smoothstep(g, 0.35, 0.65)
    return c, g
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=495)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=496)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=497), amount=0.04, freq=4, seed=498)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=499).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
leaf_ = "#d9b566" * (0.82 + 0.2 * felt + 0.12 * gr)
material(relief=0.0038, tile_size=1.2, base=surface(albedo=mix(tint * (0.86 + 0.13 * gr + 0.12 * felt), leaf_, p.gold), roughness=mix((0.5 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), 0.3 + 0.2 * felt + 0.1 * hand, p.gold), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old, metallic=p.gold))
