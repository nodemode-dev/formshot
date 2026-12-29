# Green slate, 1.5 m across: in a pinwheel of large and small squares, green-grey layers split by hand, riven
veins = 0.6        # strength of the veins
gloss = 0.34       # polish of the surface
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
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
line = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=23), amount=0.07, freq=4, octaves=4, seed=24).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=5, octaves=7, gain=0.56, mode="ridged", seed=26), amount=0.05, freq=5, octaves=3, seed=27)
stone = palette(id=t.id, colors=[(0.0, "#4d5b50"), (0.33, "#5e6d60"), (0.67, "#6f7c6c"), (1.0, "#414d45")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#8d8a6a", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6b645a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.008, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.12 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.55 * split) * face * 0.6))
