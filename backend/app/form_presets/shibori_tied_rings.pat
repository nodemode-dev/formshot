# Shibori, tied rings, 50 cm across: rows of small bound circles, white rings with radiating pleats and dark hearts on deep indigo
creased = 0.5   # creases left by the tying
washed = 0.2   # faded by washing
@pixel(units=6, out="color")
def drawn(x, y):
    i, j = floor(x), floor(y + 0.5 * (floor(x) % 2))
    c = mix("#1f3160", "#2f4a80", 0.5 + 0.8 * fbm(x, y, 1.2, 1.2, 341, 6, 0.6))
    px, py = x - i - 0.5 - 0.1 * (rnd(i, j % 6, 342) - 0.5), y + 0.5 * (i % 2) - j - 0.5 - 0.1 * (rnd(i, j % 6, 343) - 0.5)
    r, a = hypot(px, py), atan2(py, px)
    p = 0.5 + 0.5 * cos(a * (15 + floor(5 * rnd(i, j % 6, 344))) + 6 * rnd(i, j % 6, 345) + 2 * noise(x, y, 0.2, 0.2, 346))
    R = 0.27 + 0.06 * rnd(i, j % 6, 347) + 0.02 * noise(x, y, 0.15, 0.15, 348)
    g = smoothstep(r, R + 0.05 + 0.1 * p, R - 0.02) 
    g = g * smoothstep(r, 0.5 * R - 0.06 * p, 0.5 * R + 0.02 + 0.05 * p)
    g = max(g, smoothstep(r, 0.05, 0.03))
    g = max(g, 0.75 * smoothstep(abs(r - 0.33 * R), 0.02, 0.0))
    c = mix(c, "#dfe3e4", g * (0.75 + 0.25 * p))
    c = mix(c, "#4a6ba3", 0.4 * smoothstep(r, 0.47, 0.38) * p * (1 - g))
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=662)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=663)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=664)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=665)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=666).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
