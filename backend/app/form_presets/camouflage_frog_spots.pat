# Frog-skin camouflage, 60 cm across: rounded spots within spots in leaf green, olive, brown and tan like a tree frog
washed = 0.3   # faded by washing
creased = 0.6   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#a9a577"
    c = mix(c, "#6f8250", ink((noise(x, y, 0.13, 0.11, 571) + 0.35 * noise(x, y, 0.06, 0.06, 572) - 0.04) * 0.05))
    c = mix(c, "#3f5a3a", ink((noise(x, y, 0.1, 0.085, 573) + 0.3 * noise(x, y, 0.045, 0.045, 574) - 0.3) * 0.05))
    c = mix(c, "#6b4a32", ink((noise(x, y, 0.085, 0.075, 575) + 0.25 * noise(x, y, 0.04, 0.04, 576) - 0.42) * 0.05))
    c = mix(c, "#c9bf90", ink((noise(x, y, 0.045, 0.04, 577) - 0.62) * 0.03))
    return c
p    = drawn()
up   = aniso_noise(scale=(190, 24), octaves=3, gain=0.75, seed=596)
over = aniso_noise(scale=(24, 190), octaves=3, gain=0.75, seed=597)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=598)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=599).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=600).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.85 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
