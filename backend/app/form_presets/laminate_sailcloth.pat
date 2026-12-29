# Laminate sailcloth, 30 cm across: clear crackled film over a grid of black and gold yarns with slanting crosses, racing sails and light packs
crackle = 0.5      # creases in the film
@pixel(units=12, out="grid diag id")
def yarn(x, y):
    a, b = x / 2 - floor(x / 2 + 0.5), y / 3 - floor(y / 3 + 0.5)
    g = max(sqrt(max(1 - (a / 0.022) ** 2, 0)), sqrt(max(1 - (b / 0.04) ** 2, 0)))
    p, q = (x + y) / 3, (x - y) / 3
    c, d = p - floor(p + 0.5), q - floor(q + 0.5)
    h_ = max(sqrt(max(1 - (c / 0.045) ** 2, 0)), sqrt(max(1 - (d / 0.045) ** 2, 0)))
    return g, h_, floor(x) + 12 * floor(y) + 1
p    = yarn()
f    = folded(count=(7, 7), fold=0.0, rumple=0.3, crumple=0.9, stiff=1.0, seed=874)
fx   = fbm(freq=128, octaves=3, gain=0.9, seed=229)
soft = fbm(freq=4, octaves=5, gain=0.6, seed=40)
film = mix("#8c979c", "#bcc7ca", 0.5 * soft + 0.3 * fx + 0.2 * f.height)
body = mix(film, "#c4963c", p.diag.smoothstep(0.1, 0.4) * 0.9)
body = mix(body, "#26272a", p.grid.smoothstep(0.1, 0.4))
body = mix(body, "#e6ebea", f.crease * crackle * 0.7)
material(relief=0.006, tile_size=0.3, base=surface(albedo=body, roughness=0.14 + 0.1 * fx + 0.25 * f.crease * crackle, height=0.75 * f.height + 0.1 * p.grid + 0.07 * p.diag))
