# Tiger stripe camouflage, 80 cm across: torn black and brown stripes lying across light and jungle green, brushed ends, faded cotton
washed = 0.35   # faded by washing
creased = 0.7   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=1, out="color")
def drawn(x, y):
    v = y + 0.05 * fbm(x, y, 0.4, 0.3, 561, 4)
    a = fbm(x, v, 0.32, 0.085, 562, 5, 0.55)
    b = fbm(x + 0.31, v, 0.4, 0.075, 563, 5, 0.55)
    e = fbm(x, v, 0.5, 0.11, 564, 5, 0.55)
    g = 0.05 * noise(x, y, 0.05, 0.004, 565)
    c = "#8f9467"
    c = mix(c, "#4f6440", ink((e + g) * 0.1))
    c = mix(c, "#7a5a3a", ink((b + g - 0.16) * 0.1))
    c = mix(c, "#2a2b28", ink((a + g - 0.1) * 0.1))
    return c
p    = drawn()
up   = aniso_noise(scale=(190, 24), octaves=3, gain=0.75, seed=499)
over = aniso_noise(scale=(24, 190), octaves=3, gain=0.75, seed=500)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=501)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=502).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=503).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0107, tile_size=0.8, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.85 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
