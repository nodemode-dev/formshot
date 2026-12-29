# Combed plaster, 80 cm across: a notched comb drawn in overlapping fans, sharp ridges in soft grey gypsum
depth = 0.7        # depth of the comb
@pixel(units=4, out="ridge id edge")
def fans(x, y):
    top, rr, me, ee = -1, 0, 0, 0
    for k in range(3):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - i - off - 0.5, y - j * 0.5
        r = hypot(dx, dy) + 0.008 * noise(x, y, 0.3, 0.3, 3)
        if r < 0.71 and top < 0:
            top, rr, me, ee = 1, r, 1 + (i + 4) % 4 + 4 * ((j + 8) % 8), 0.71 - r
    return 0.5 + 0.5 * cos(rr * 6.2832 * 16), me, ee
f    = fans()
r    = tile_random(f.id, seed=2).value
fine = fbm(freq=90, octaves=5, gain=0.85, seed=3)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=4)
crumb = fbm(freq=40, octaves=5, gain=0.8, seed=5).smoothstep(0.62, 0.75)
lip  = f.edge.smoothstep(0.03, 0)
h    = f.ridge.pow(0.7) * (1 - 0.4 * crumb) * (1 - 0.6 * lip)
col  = mix("#8f8d88", "#c3c1ba", 0.45 * h + 0.3 * soft + 0.25 * fine) * (0.93 + 0.1 * r)
material(relief=0.012, tile_size=0.8, base=surface(albedo=col, roughness=0.9, height=depth * h + 0.06 * fine + 0.1 * soft + 0.12 * lip))
