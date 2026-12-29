# Pippy yew, 60 cm across: orange heart and cream sapwood with clusters of tiny knots the grain swirls about
pips  = 0.5  # clusters of small knots
sap   = 0.45  # share of cream sapwood
@pixel(units=20, out="line pip ring rim")
def figure(x, y):
    push, pip, ring = 0, 0, 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 20, j % 20
            c = noise(i + 0.5, j + 0.5, 6, 6, 311)
            if rnd(u, v, 312) < 1.6 * (c - 0.42 + 0.5 * pips):
                dx, dy = x - i - rnd(u, v, 313), (y - j - rnd(u, v, 314)) * 0.75
                s = 0.08 + 0.2 * rnd(u, v, 315) ** 2
                d = hypot(dx, dy)
                push += dx * 1.4 * exp(-d * d / s / s / 7)
                pip = max(pip, smoothstep(d, s, s * 0.6))
                ring = max(ring, smoothstep(abs(d - s * 1.15), s * 0.4, 0))
    q = x - push + 0.5 * noise(x, y, 7, 14, 316)
    k = q / 20 * 34
    return 0.5 + 0.15 * sin(k * 3.14159 + 4 * noise(q, y, 3, 30, 319)) + 0.65 * fbm(q, y, 1.1, 24, 317, 6, 0.75), pip, ring, abs(x / 20 - 0.5) * 2 + 0.16 * noise(x, y, 6, 12, 318) + 0.02 * fbm(x, y, 1, 3, 320, 4)
f    = figure()
d    = fine_detail(size=0.012, specks=0.2, pits=0.1, seed=7129)
heart = ramp(f.line, [(0, "#8c431c"), (0.5, "#bd6c34"), (1, "#dc9a5c")])
cream = ramp(f.line, [(0, "#d6b27c"), (1, "#eed9b0")])
wood = mix(cream, heart, (f.rim - 0.62 * sap).smoothstep(0, 0.03)) * (0.82 + 0.36 * d.tone)
wood = mix(mix(wood, "#e3a869", f.ring * 0.35), "#4c2414", f.pip * 0.85)
material(relief=0.0004, tile_size=0.6, base=surface(albedo=wood, roughness=0.26 + 0.08 * f.line, height=0.5 + 0.1 * f.line - 0.08 * f.pip))
