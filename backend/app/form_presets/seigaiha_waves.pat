# Seigaiha, blue sea waves, 40 cm across: overlapping ripple arcs in rows, white lines on indigo that pales from row to row, dyed cotton
washed = 0.3   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=4, out="color")
def drawn(x, y):
    b, br_, cx = 9, 0, 0
    for K in range(4):
        j = floor(y * 4) + K
        i = round(x - 0.5 * (j % 2))
        r = hypot(x - i - 0.5 * (j % 2), y - j / 4 - 0.02)
        if r < 0.5:
            b, br_, cx = r, j % 16, i % 4
    s = 0.35 + 0.65 * rnd(cx, br_, 501)
    c = mix("#1f3566", "#44659c", s * (1 - b))
    c = mix(c, "#e6e4d8", ink(max(0.017 - abs(b - 0.482), max(0.014 - abs(b - 0.36), max(0.012 - abs(b - 0.24), 0.05 - b)))))
    c = mix(c, "#e6e4d8", ink(0.011 - abs(b - 0.13)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=560)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=561)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=562)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=563).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=564).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0076, tile_size=0.4, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
