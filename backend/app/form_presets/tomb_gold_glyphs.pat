# Tomb wall, 1.2 m across: columns of carved signs in gold leaf on dark stone, rubbed, chipped and dusty
worn = 0.45        # gold rubbed away
@pixel(units=6, out="cut rule_")
def signs(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    rul = smoothstep(0.5 - abs(a), 0.035, 0.02)
    k = floor(rnd(i, j, 1) * 8)
    fl = 1 - 2 * (rnd(i, j, 2) > 0.5)
    u, v = a * fl, b
    d = 9
    if k == 0:
        d = min(abs(hypot(u, v * 1.7) - 0.27), hypot(u, v) - 0.08)
    elif k == 1:
        d = min(abs(hypot(u, v + 0.17) - 0.12), min(box(u, v - 0.14, 0.03, 0.22), box(u, v - 0.02, 0.18, 0.03)))
    elif k == 2:
        d = abs(v - 0.09 * sin(u * 26)) * 0.6
        d = max(min(d, abs(v - 0.2 - 0.09 * sin(u * 26)) * 0.6), abs(u) - 0.32)
    elif k == 3:
        d = min(hypot(u - 0.16, v + 0.2) - 0.09, max(hypot(u + 0.02, (v - 0.02) * 1.5) - 0.24, -(v + 0.16)))
        d = min(d, min(box(u - 0.03, v - 0.27, 0.02, 0.1), box(u - 0.09, v - 0.27, 0.02, 0.1)))
    elif k == 4:
        d = max(abs(u) * 0.8 + v * 0.45 - 0.17, -v - 0.32)
    elif k == 5:
        d = min(abs(hypot(u, v) - 0.22), hypot(u, v) - 0.07)
        d = min(d, box(u, v - 0.32, 0.26, 0.025))
    elif k == 6:
        d = min(box(u + 0.17, v, 0.03, 0.3), min(box(u, v + 0.27, 0.2, 0.03), max(abs(hypot(u + 0.02, v + 0.08) - 0.19) - 0.02, -u)))
    else:
        d = min(box(u, v, 0.3, 0.04), min(box(u - 0.18, v - 0.15, 0.03, 0.15), box(u + 0.18, v + 0.15, 0.03, 0.15)))
    d += 0.008 * fbm(x, y, 0.1, 0.1, 5)
    return smoothstep(d, 0.035, 0.01), rul
s    = signs()
d    = fine_detail(size=0.02, specks=0.45, pits=0.45, cracks=0.3, seed=1)
soft = fbm(freq=5, octaves=9, gain=0.69, seed=2)
chip = scatter(count=46, size=0.035, scale=(0.15, 1), softness=1, rough=1, seed=3)
leaf = max(s.cut, s.rule_) * (soft + 0.25 * d.tone - 0.28 - 0.4 * worn).smoothstep(0, 0.05)
g    = (leaf * (1 - chip.height.smoothstep(0.1, 0.2))).threshold(0.5)
stone = palette(colors=[(0, "#4a4038"), (0.5, "#5f5247"), (0.8, "#3a322c"), (1, "#75675a")], size=0.12, seed=4) * (0.5 + d.tone)
stone = mix(stone, "#a08f74", soft.smoothstep(0.55, 0.8) * 0.4)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(mix(stone, "#2a231d", s.cut * 0.5), mix("#cf9c40", "#f0cc7c", d.tone), g), metallic=g, roughness=mix(0.88, 0.28 + 0.16 * d.tone, g), height=0.75 - 0.4 * s.cut - 0.25 * s.rule_ - 0.3 * chip.height + 0.1 * d.height + 0.08 * soft))
