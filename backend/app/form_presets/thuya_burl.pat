# Thuya burl, 40 cm across: golden brown root wood strewn with clusters of dark round knots like a leopard, resinous shine
knots_= 0.55  # how many knots
@pixel(units=14, out="dot ring swirl")
def roots(x, y):
    dot, ring, f = 0, 0, 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 14, j % 14
            c = noise(i + 0.5, j + 0.5, 4.5, 4.5, 511)
            for k in range(2):
                if rnd(u, v, 512 + k) < 1.5 * (c - 0.35 + 0.75 * knots_):
                    dx, dy = x - i - rnd(u, v, 514 + k), y - j - rnd(u, v, 517 + k)
                    s = 0.09 + 0.13 * rnd(u, v, 520 + k)
                    d = hypot(dx, dy) * (1 + 0.3 * noise(x, y, 0.4, 0.4, 522))
                    dot = max(dot, smoothstep(d, s, s * 0.55) * (0.6 + 0.4 * rnd(u, v, 523 + k)))
                    ring = max(ring, smoothstep(abs(d - s * 1.5), s * 0.6, 0))
                    f += exp(-d * d / s / s / 6)
    p = 2.2 * f + 5 * fbm(x, y, 5, 5, 525, 4, 0.5)
    return dot, ring, 0.5 + 0.5 * sin(p * 5)
f    = roots()
silk = fbm(freq=70, octaves=4, gain=0.8, seed=8687)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=793)
wood = ramp((0.35 * f.swirl + 0.35 * silk + 0.35 * soft).clamp(), [(0.15, "#7c4720"), (0.45, "#a9682f"), (0.75, "#cd9048"), (1, "#e2b36c")])
wood = mix(mix(wood, "#d99b50", f.ring * 0.35), "#321a10", f.dot * 0.9)
material(relief=0.0003, tile_size=0.4, base=surface(albedo=wood, roughness=0.13 + 0.09 * silk, height=0.5 + 0.07 * silk - 0.05 * f.dot))
