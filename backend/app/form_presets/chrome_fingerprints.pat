# Mirror chrome, 20 cm across: near-perfect polish with fingerprints, dust and a few pits lifting at the plate
prints = 0.5       # number of fingerprints
@pixel(units=5, out="ridge")
def whorls(x, y):
    best = 0
    for k in range(int(4 + 14 * prints)):
        cx, cy, an = 5 * rnd(k, 1, 1), 5 * rnd(k, 2, 1), 6.2832 * rnd(k, 3, 1)
        dx, dy = x - cx, y - cy
        dx -= 5 * round(dx / 5)
        dy -= 5 * round(dy / 5)
        a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        e = hypot(a / 0.36, b / 0.27)
        if e < 1:
            r = hypot(a * 0.75, b + 0.06 * sin(a * 7)) + 0.03 * noise(x, y, 0.15, 0.15, 5)
            best = max(best, (0.5 + 0.5 * sin(r * 150)) * smoothstep(e, 1, 0.75) * smoothstep(fbm(x, y, 0.12, 0.12, 6), -0.35, 0.2))
    return best
p    = whorls()
pit  = scatter(count=30, size=0.0028, scale=(0.3, 1), softness=1, seed=2)
dust = (white_noise(cells=512, seed=3) - 0.99).smoothstep(0, 0.004)
soft = fbm(freq=4, octaves=3, gain=0.4, seed=4)
material(relief=0.0008, tile_size=0.2, base=surface(albedo=mix("#c9cdd0", "#dfe2e4", soft), metallic=1, roughness=0.025 + 0.2 * p + 0.3 * dust + 0.3 * pit, height=0.6 + 0.1 * soft + 0.02 * p - 0.4 * pit))
