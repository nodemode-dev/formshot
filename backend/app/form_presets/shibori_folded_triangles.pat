# Shibori, folded and clamped, 80 cm across: indigo soaked in from the edges of a triangle fold, white stars and hexagons with feathered rims
creased = 0.5   # creases left by the tying
washed = 0.2   # faded by washing
@pixel(units=7, out="color")
def drawn(x, y):
    x, y = (x + 0.2) % 7, (y + 0.3) % 7
    Y = y * 0.98974
    a, b = x - Y * 0.57735, Y * 1.154701
    i, j = floor(a), floor(b)
    u, v = a - i, b - j
    s = 0
    if u + v > 1:
        u, v, s = 1 - u, 1 - v, 1
    w = 1 - u - v
    m = min(u, min(v, w))
    k = max(u, max(v, w))
    n = fbm(x, y, 0.5, 0.5, 331, 6, 0.62)
    f = fbm(x, y, 0.09, 0.09, 332, 4, 0.6)
    d = m + 0.05 * n + 0.02 * f
    q = k + 0.05 * n + 0.02 * f
    g = smoothstep(d, 0.17, 0.05) 
    g = max(g * smoothstep(q, 0.95, 0.8), 0.95 * smoothstep(abs(d - 0.235), 0.022, 0.0) * 0.7)
    g = max(g, 0.5 * smoothstep(abs(q - 0.87), 0.03, 0))
    c = mix("#e9e8e0", "#23386b", g)
    c = mix(c, "#4f74a8", 0.55 * smoothstep(d, 0.27, 0.12) * (1 - g))
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=666)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=667)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=668)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=669)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=670).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.0107, tile_size=0.8, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
