# Beech bark, 60 cm across: smooth silver-grey skin like an elephant, fine cross wrinkles, dark branch scars under drooping eyebrows

lichen = 0.4       # pale and green flecks
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="pit brow puff")
def eyes(x, y):
    pit, brow, puff = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 3) % 3, (j + 3) % 3
            if rnd(a, b, 411) < 0.55:
                c = 0.55 + 0.6 * rnd(a, b, 412)
                dx = (x - i - 0.2 - 0.6 * rnd(a, b, 413)) / c + 0.03 * noise(x, y, 0.15, 0.15, 414)
                dy = (y - j - 0.3 - 0.4 * rnd(a, b, 415)) / c + 0.03 * noise(x, y, 0.15, 0.15, 416)
                r = hypot(dx, dy * 1.5)
                pit = max(pit, smoothstep(r, 0.12, 0.07))
                puff = max(puff, smoothstep(r, 0.34, 0.1))
                for k in range(3):
                    q = dy + 0.09 + 0.05 * k - (0.75 - 0.12 * k) * abs(dx) + 0.3 * dx * dx
                    brow = max(brow, smoothstep(abs(q), 0.026, 0.006) * smoothstep(abs(dx), 0.42 - 0.07 * k, 0.1) * (1 - 0.25 * k))
    return pit, brow, puff
e    = eyes()
soft = fbm(freq=3, octaves=6, gain=0.55, seed=417)
wr   = warp(aniso_noise(scale=(4, 70), octaves=4, gain=0.6, seed=418), amount=0.05, freq=3, octaves=3, seed=419).smoothstep(0.6, 0.8)
li   = colonies(size=0.03, levels=3, amount=0.1 + 0.45 * lichen, form="rosette", porosity=0.4, feather=0.4, seed=420)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, cracks=0.05, seed=410)
skin = palette(colors=[(0, "#9a9a90"), (0.45, "#b3b1a5"), (0.8, "#878a7e"), (1, "#a2a68c")], size=0.25, detail=0.5, seed=409) * (0.66 + 0.4 * d.tone + 0.3 * soft)
skin = mix(skin, "#4f4c44", (0.35 * wr + 0.75 * e.brow).clamp())
skin = mix(skin, "#38342e", e.pit * 0.85)
material(relief=0.02 * (0.5 + depth), tile_size=0.6, base=surface(albedo=mix(skin, mix("#c9ccbd", "#9fae7c", soft.smoothstep(0.45, 0.6)), li.mask * 0.55), roughness=0.6 + 0.18 * d.tone, height=0.3 + 0.35 * soft + 0.22 * e.puff - 0.07 * wr - 0.16 * e.brow - 0.28 * e.pit + 0.02 * li.height + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
