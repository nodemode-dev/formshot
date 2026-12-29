# Zip bags, 30 cm across: clear press-seal bags spread over each other, blue zip lines, cloudy film with soft wrinkles
wrinkle = 0.5      # wrinkles in the film
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=8, out="height id edge zip n")
def bags(x, y):
    top, me, ee, zz, n = 0, 0, 1, 0, 0
    for k in range(13):
        an = 6.2832 * rnd(k, 1, 241)
        dx, dy = x - 8 * rnd(k, 2, 249), y - 8 * rnd(k, 3, 260)
        dx -= 8 * round(dx / 8)
        dy -= 8 * round(dy / 8)
        a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        w, l = 1.35 + 0.4 * rnd(k, 4, 3), 1.9 + 0.4 * rnd(k, 5, 3)
        e = min(w - abs(a), l - abs(b))
        if e > 0:
            n += 1
            top, me, ee = k + 1, k + 1, e
            zz = smoothstep(abs(abs(b + l - 0.42) - 0.045), 0.03, 0.01)
    return top / 13, me, ee, zz, n
p    = bags()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=267)
f    = folded(count=(3, 3), fold=0, rumple=0.7, crumple=0.35, stiff=0.7, uneven=0.9, seed=276) 
wr   = warp(fbm(freq=7, octaves=4, gain=0.55, mode="ridged", seed=284), by=vec2(tile_random(p.id, seed=295).value, tile_random(p.id, seed=302).value), amount=0.3)
seal = p.edge.smoothstep(0.1, 0.06) * p.edge.smoothstep(0, 0.02)
film = mix("#8fa0a8", "#e6ecee", (0.12 * p.n + 0.35 * wr + 0.2 * soft).clamp())
material(relief=0.014, tile_size=0.3, base=surface(albedo=(mix(mix(film, "#f0f0ee", 0.6 * seal), "#2f6fb5", p.zip * 0.8)) * (1 - 0.4 * vary * tile_random(p.id, seed=311).value),
    roughness=0.1 + 0.12 * soft + 0.2 * seal, height=(0.5 * p.height + wrinkle * (0.35 * wr + 0.25 * f.height) + 0.06 * seal + 0.1 * p.zip) * (0.4 + 1.2 * depth)))
