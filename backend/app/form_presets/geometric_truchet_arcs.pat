# Truchet arc print, 60 cm across: square tiles turned at random so that triple quarter rings join in endless loops, terracotta on cream
washed = 0.2   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=8, out="color")
def drawn(x, y):
    i, j = floor(x), floor(y)
    f, g = x - i, y - j
    if rnd(i, j, 661) > 0.5:
        f = 1 - f
    r = min(hypot(f, g), hypot(1 - f, 1 - g))
    c = "#eadfc9"
    if (hypot(f, g) < 0.5 or hypot(1 - f, 1 - g) < 0.5) == (rnd(i, j, 661) > 2):
        c = "#eadfc9"
    b = abs(r - 0.5)
    c = mix(c, "#b5533a", ink(0.27 - b))
    c = mix(c, "#eadfc9", ink(0.19 - b))
    c = mix(c, "#2f4a52", ink(0.13 - b))
    c = mix(c, "#e0a94f", ink(0.05 - b))
    return c
p    = drawn()
up   = aniso_noise(scale=(110, 7), octaves=4, gain=0.8, seed=726)
over = aniso_noise(scale=(7, 110), octaves=4, gain=0.8, seed=727)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=728)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=729)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
