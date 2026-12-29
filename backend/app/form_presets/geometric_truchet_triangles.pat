# Half-square triangle print, 60 cm across: squares split corner to corner in random directions, five inks from ochre to ink blue
washed = 0.25   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=10, out="color")
def drawn(x, y):
    x, y = (x + 0.37) % 10, (y + 0.41) % 10
    i, j = floor(x), floor(y)
    f, g = x - i - 0.5, y - j - 0.5
    k = floor(4 * rnd(i, j, 671))
    if k % 2 == 1:
        f = -f
    if k > 1:
        f, g = -f, -g
    A, B = "#e4d8bf", "#2f4258"
    r = rnd(i, j, 672)
    if r > 0.25:
        B = "#c9633f"
    if r > 0.5:
        B = "#5f8a86"
    if r > 0.72:
        B = "#d9a441"
    if r > 0.9:
        A = "#c9b99a"
    c = mix(A, B, ink((f + g) * 0.7071))
    c = mix(c, "#e4d8bf", 0.6 * ink(0.02 - abs((f + g) * 0.7071 - 0.2)) * step(0.62, rnd(i, j, 673)))
    return c
p    = drawn()
up   = aniso_noise(scale=(110, 7), octaves=4, gain=0.8, seed=530)
over = aniso_noise(scale=(7, 110), octaves=4, gain=0.8, seed=531)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=532)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=533)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
