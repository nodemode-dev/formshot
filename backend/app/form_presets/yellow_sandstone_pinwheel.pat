# Yellow sandstone, 1.5 m across: in a pinwheel of large and small squares, golden sand in faint beds, worn by feet
veins = 0.6        # strength of the beds
gloss = 0.5       # polish of the surface
@pixel(units=10, out="height id uv")
def lay(x, y):
    m0, n0 = floor((2 * x + y) / 5), floor((2 * y - x) / 5)
    for m in range(4):
        for n in range(4):
            ox, oy = 2 * (m0 + m - 2) - (n0 + n - 2), (m0 + m - 2) + 2 * (n0 + n - 2)
            for s in (2, 1):
                px, py = x - ox - 2 * (s == 1), y - oy
                if px >= 0 and px < s and py >= 0 and py < s:
                    e = min(min(px, s - px), min(py, s - py))
                    return smoothstep(e, 0.0112, 0.0112 + 0.016), 1 + (ox + 40) % 10 + 10 * ((oy + 40) % 10) + 200 * (s == 1), (px / s, py / s)
    return 0, 0, (0.5, 0.5)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
beds = warp(aniso_noise(scale=(2, 30), octaves=6, gain=0.62, seed=23), amount=0.012, freq=5, octaves=4, seed=24)
line = beds.smoothstep(0.52, 0.8) * 0.6
stone = palette(id=t.id, colors=[(0.0, "#c39a5a"), (0.33, "#d1ab6d"), (0.67, "#debd84"), (1.0, "#b3884a")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#94682f", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6b645a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.003, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.14 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
