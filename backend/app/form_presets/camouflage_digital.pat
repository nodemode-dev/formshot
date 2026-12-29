# Pixel camouflage, 50 cm across: desert camouflage built of small square steps in sand, tan, brown and grey green
washed = 0.35   # faded by washing
creased = 0.5   # creases from handling
@pixel(units=96, out="color")
def drawn(x, y):
    i, j = floor(x) + 0.5, floor(y) + 0.5
    I, J = floor(x / 2) * 2 + 1.0, floor(y / 2) * 2 + 1.0
    a = fbm(I, J, 22, 14, 541, 4, 0.55) + 0.12 * (rnd(I, J, 542) - 0.5)
    b = fbm(i, j, 18, 12, 543, 5, 0.6) + 0.16 * (rnd(i, j, 544) - 0.5)
    d = fbm(I, J, 12, 9, 545, 4, 0.6) + 0.12 * (rnd(I, J, 546) - 0.5)
    c = "#c4b08a"
    if a > 0.08:
        c = "#a08a63"
    if b > 0.17:
        c = "#7d8066"
    if d > 0.26:
        c = "#5b4a3a"
    if d < -0.33:
        c = "#d9cbab"
    return c
p    = drawn()
up   = aniso_noise(scale=(200, 24), octaves=3, gain=0.75, seed=700)
over = aniso_noise(scale=(24, 200), octaves=3, gain=0.75, seed=701)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=702)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=703).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=704).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.85 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
