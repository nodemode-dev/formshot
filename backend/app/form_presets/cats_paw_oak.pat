# Cat's paw oak, 80 cm across: plain brown oak marked by scattered groups of little knots, as if a cat had walked over it
paws  = 0.5  # how many paw marks
@pixel(units=6, out="line pip ring")
def figure(x, y):
    push, pip, ring = 0, 0, 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 6, j % 6
            if rnd(u, v, 611) < 0.15 + 0.7 * paws:
                cx, cy = i + 0.2 + 0.6 * rnd(u, v, 612), j + 0.2 + 0.6 * rnd(u, v, 613)
                for k in range(5):
                    dx, dy = x - cx - 0.34 * (rnd(u + 6 * k, v, 614) - 0.5), (y - cy - 0.4 * (rnd(u + 6 * k, v, 615) - 0.5)) * 0.8
                    s = 0.024 + 0.035 * rnd(u + 6 * k, v, 616)
                    d = hypot(dx, dy) * (1 + 0.4 * noise(x, y, 0.08, 0.08, 617))
                    push += dx * exp(-d * d / s / s / 8)
                    pip = max(pip, smoothstep(d, s, s * 0.5))
                    ring = max(ring, smoothstep(abs(d - s * 1.5), s * 0.7, 0))
    q = x - 1.3 * push + 0.25 * noise(x, y, 2.4, 6, 618)
    return 0.5 + 0.55 * fbm(q, y, 0.4, 14, 619, 6, 0.78), pip, ring
f    = figure()
pore = scratches(count=5000, length=(0.006, 0.03), width=0.0009, angle=90, angle_spread=3, seed=1171)
soft = fbm(freq=3, octaves=7, gain=0.6, seed=5885)
wood = ramp(f.line, [(0.1, "#76502f"), (0.45, "#9f7549"), (0.85, "#c09a69")]) * (0.84 + 0.32 * soft)
wood = mix(mix(mix(wood, "#c69a63", f.ring * 0.4), "#2f1b10", f.pip * 0.9), "#4a2f1a", pore * 0.4)
material(relief=0.0007, tile_size=0.8, base=surface(albedo=wood, roughness=0.38 + 0.14 * pore, height=0.5 + 0.12 * f.line - 0.2 * pore - 0.2 * f.pip + 0.08 * f.ring))
