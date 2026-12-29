# Crocodile back armour, 50 cm across: rows of square bony scutes with high ridges, pebbled skin in the joints, pond mud
mud = 0.4          # dried mud between the scutes
@pixel(units=6, out="height id keel e")
def scutes(x, y):
    best, me, kl, ed = -1, 0, 0, 0
    j = floor(y)
    for g in range(3):
        i = floor(x) + g - 1
        u, v = i % 6, j % 6
        dx, dy = x - i - 0.5 - 0.05 * (rnd(u, v, 1351) - 0.5), y - j - 0.5
        half = 0.40 + 0.07 * rnd(u, v, 1352)
        e = -box(dx, dy + 0.05 * dx * dx, half, 0.43, 0.14) + 0.035 * fbm(x, y, 0.25, 0.25, 1353, 4)
        if e > best:
            k = smoothstep(abs(dx + 0.03 * noise(x, y, 0.4, 0.4, 1354)), 0.2, 0.0) ** 1.4 * smoothstep(dy, -0.45, 0.25)
            best, me, kl, ed = e, 1 + u + 6 * v, k, e
    on = smoothstep(ed, 0, 0.07)
    return on * (0.35 + 0.65 * kl), me * (ed > 0), kl * on, ed
s    = scutes()
r    = tile_random(s.id, seed=1361).value
peb  = worley(scale=60, bend=0.3, seed=1362)
dome = (1 - 1.8 * peb.f1).clamp()
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.6, cracks=0.4, seed=1363)
on   = s.e.smoothstep(0, 0.03)
horn = mix("#4b4a38", "#8b8464", 0.4 * r + 0.5 * s.keel) * (0.5 + d.tone)
skin = mix("#4a4334", "#77694e", dome)
col  = mix(mix(skin, "#a08a62", mud * (1 - dome)), horn, on)
material(relief=0.07, tile_size=0.5, base=surface(albedo=col, roughness=0.66 + 0.15 * d.tint, height=max(s.height, 0.13 * dome) + 0.05 * d.height * on))
