# 1960s op art circle wallpaper, 60 cm across: black and white squares with counterchanged circles that swell and shrink across the wall
aged = 0.2   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=8, out="color")
def drawn(x, y):
    x += 0.5
    y += 0.5
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    odd = (i + j) % 2
    r = 0.27 + 0.17 * sin(0.7854 * (i + 0.5)) * sin(0.7854 * (j + 0.5))
    f = ink(r - hypot(px, py))
    g = ink(0.45 * r - hypot(px + 0.05, py + 0.05))
    f = f * (1 - g)
    f = mix(f, 1 - f, odd)
    c = mix("#ebe8df", "#26272a", f)
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=337)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=338)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=339), amount=0.04, freq=4, seed=340)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=341).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.6 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
