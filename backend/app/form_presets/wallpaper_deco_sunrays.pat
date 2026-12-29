# Art Deco sunray wallpaper, 70 cm across: rays bursting from alternate corners in coral, sand and black with gold rims
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=4, out="color gold")
def drawn(x, y):
    i, j = floor(x / 2), floor(y)
    px, py = x - 2 * i, 1 - (y - j)
    if (i + j) % 2 == 1:
        px = 2 - px
    r, a = hypot(px, py * 1.0), atan2(py, px) / 1.5708
    m = floor(a * 11)
    c = "#23262b"
    if m % 3 == 0:
        c = "#d9785c"
    if m % 3 == 1:
        c = "#ecd9b4"
    c = mix(c, "#f0c78f", 0.35 * smoothstep(r, 0.3, 1.9) * step(0.5, m % 3))
    c = mix(c, "#2b4a4c", ink(0.42 - r))
    c = mix(c, "#d9785c", ink(0.3 - r))
    c = mix(c, "#ecd9b4", ink(0.18 - r))
    g = ink(0.012 - abs(r - 0.42))
    g = max(g, ink(0.014 - min(min(px, 2 - px), min(py, 1 - py))))
    g = max(g, ink(0.006 - r * 0.1428 * abs(a * 11 - round(a * 11)) * step(0.42, r)))
    g = smoothstep(g, 0.35, 0.65)
    return c, g
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=234)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=235)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=236), amount=0.04, freq=4, seed=237)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=238).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
leaf_ = "#d0ac62" * (0.82 + 0.2 * felt + 0.12 * gr)
material(relief=0.0029, tile_size=0.7, base=surface(albedo=mix(tint * (0.86 + 0.13 * gr + 0.12 * felt), leaf_, p.gold), roughness=mix((0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), 0.3 + 0.2 * felt + 0.1 * hand, p.gold), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old, metallic=p.gold))
