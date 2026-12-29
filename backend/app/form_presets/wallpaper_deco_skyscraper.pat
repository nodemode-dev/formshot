# Art Deco skyscraper wallpaper, 50 cm across: stepped towers rising side by side, lit windows, silver edges, grey, black and jade
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color gold")
def drawn(x, y):
    px = near(x - 0.5, 1)
    q = floor(abs(px) * 10)
    e = y + 0.22 * q - 0.02 * q * q
    i = floor(e / 2)
    t = e - 2 * i
    c = "#26292e"
    if t > 0.34:
        c = "#7fa394"
    if t > 0.62:
        c = "#d6d3c4"
    if t > 0.78:
        c = "#3e6a62"
    if t > 1.45:
        c = "#55606a"
    u, v = abs(px) * 10 - q - 0.5, near(y * 14, 1)
    if t > 0.85 and t < 1.4 and q % 2 == 0:
        c = mix(c, "#ecd891", ink(min(0.28 - abs(u), 0.3 - abs(v)) * 0.08))
    g = ink(0.012 - abs(near(t - 0.34, 2)))
    g = max(g, ink(0.01 - abs(t - 0.62)))
    g = max(g, ink(0.01 - abs(t - 0.78)))
    g = max(g, ink(min(0.05 - abs(u) * 0.1, 0.012 - abs(t - 1.45))))
    g = max(g, step(1.45, t) * ink(0.007 - abs(abs(u) - 0.25) * 0.1))
    g = smoothstep(g, 0.35, 0.65)
    return c, g
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=542)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=543)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=544), amount=0.04, freq=4, seed=545)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=546).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
leaf_ = "#c9ccce" * (0.82 + 0.2 * felt + 0.12 * gr)
material(relief=0.0025, tile_size=0.5, base=surface(albedo=mix(tint * (0.86 + 0.13 * gr + 0.12 * felt), leaf_, p.gold), roughness=mix((0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), 0.3 + 0.2 * felt + 0.1 * hand, p.gold), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old, metallic=p.gold))
