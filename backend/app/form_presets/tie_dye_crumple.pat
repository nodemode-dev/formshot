# Tie-dye, crumpled marble, 80 cm across: scrunched cotton with cloudy pools of teal and rust that stop at crooked white folds
creased = 0.8   # creases left by the tying
washed = 0.2   # faded by washing
@pixel(units=1, out="color")
def drawn(x, y):
    u = x + 0.09 * fbm(x, y, 0.3, 0.3, 381, 5)
    v = y + 0.09 * fbm(x, y, 0.3, 0.3, 382, 5)
    n = 1 - abs(fbm(u, v, 0.24, 0.24, 383, 5, 0.55)) * 3
    m = 1 - abs(fbm(u, v, 0.13, 0.13, 384, 5, 0.6)) * 2.6
    p = fbm(x, y, 0.3, 0.3, 385, 5, 0.6)
    c = mix("#1f6f78", "#4fa39e", smoothstep(fbm(u, v, 0.1, 0.1, 386, 6, 0.65), -0.3, 0.4))
    c = mix(c, mix("#a5532f", "#d99058", smoothstep(fbm(u, v, 0.1, 0.1, 387, 6, 0.65), -0.3, 0.4)), smoothstep(p, 0.02, 0.2))
    c = mix(c, "#274a55", 0.6 * smoothstep(m, 0.7, 0.98))
    c = mix(c, "#e9e4d8", smoothstep(n + 0.3 * p, 0.62, 0.95))
    c = mix(c, "#e9e4d8", 0.55 * smoothstep(m + 0.2 * p, 0.75, 0.9) * smoothstep(p, -0.1, -0.3))
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=298)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=299)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=300)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=301)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=302).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.0107, tile_size=0.8, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
