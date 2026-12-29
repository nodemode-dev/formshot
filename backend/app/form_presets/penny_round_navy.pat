# Navy penny tiles, 30 cm across: small glazed discs in close rows, a pale one now and then, thick white grout
pale = 0.08        # share of pale discs
@pixel(units=12, out="height id edge")
def pennies(x, y):
    h = 12 / 14
    best, me = 9, 0
    for k in range(3):
        j = floor(y / h) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        for q in range(3):
            c = i + q - 1
            r = hypot(x - (c + off + 0.5), y - (j + 0.5) * h)
            if r < best:
                best, me = r, 1 + (c + 12) % 12 + 12 * ((j + 14) % 14)
    return 1 - smoothstep(best, 0.33, 0.455), me, best
t    = pennies()
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.15, seed=4)
face = t.height.smoothstep(0.02, 0.14)
navy = ramp(r, [(0, "#101d3a"), (0.5, "#1b2f57"), (1, "#30497c")]) * (0.7 + 0.6 * d.tone)
disc = mix(navy, "#d9dcd8", (s - 1 + pale).smoothstep(0, 0.01))
grout = mix("#b8b4aa", "#dcd8cd", fbm(freq=128, octaves=4, gain=0.85, seed=5))
material(relief=0.012, tile_size=0.3, base=surface(albedo=mix(grout, disc, face),
    roughness=mix(0.9, 0.1 + 0.12 * d.tint, face), height=0.8 * t.height + 0.12 * (r - 0.5) * face + 0.03 * d.height))
