# Shibori, pole-wrapped rain, 60 cm across: slanting broken streaks like driving rain where cloth was pushed together on a pole, indigo and white
creased = 0.7   # creases left by the tying
washed = 0.2   # faded by washing
@pixel(units=8, out="color")
def drawn(x, y):
    v = x + y + 0.1 * noise(x, y, 1.2, 1.2, 351)
    i = floor(v * 4)
    f = v * 4 - i - 0.5
    k = i % 32
    u = (x - y) + 7 * rnd(k, 1, 352)
    w = noise(x + 3 * rnd(k, 2, 352), y, 0.55, 0.55, 353) + 0.6 * noise(x, y, 0.2, 0.2, 354) + 0.35 * (rnd(k, 3, 352) - 0.5)
    z = 0.27 + 0.4 * w + 0.08 * noise(x, y, 0.07, 0.07, 355)
    g = smoothstep(z - abs(f), -0.1, 0.12)
    b = smoothstep(fbm(x, y, 4, 4, 356, 4), -0.3, 0.4)
    c = mix(mix("#1f2f5c", "#34548c", b), "#e4e6e2", g)
    c = mix(c, "#7f9cc0", 0.5 * smoothstep(abs(z - abs(f)), 0.12, 0) )
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=130)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=131)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=132)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=133)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=134).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
