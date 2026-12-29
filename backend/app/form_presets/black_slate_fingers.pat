# Black slate, 1.5 m across: in squares of five fingers, blue-black layers split by hand, some rusted to orange and brown, riven
veins = 0.6        # strength of the veins
gloss = 0.34       # polish of the surface
@pixel(units=8, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 5)
    f = b * 5 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 5)
    return smoothstep(e, 0.0024, 0.0024 + 0.0088), 1 + n + 5 * (i + 8 * j), (a, f)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
line = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=23), amount=0.07, freq=4, octaves=4, seed=24).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=5, octaves=7, gain=0.56, mode="ridged", seed=26), amount=0.05, freq=5, octaves=3, seed=27)
stone = palette(id=t.id, colors=[(0.0, "#2c2f33"), (0.33, "#383b40"), (0.67, "#45484d"), (1.0, "#26282c")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6a6c70", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
rust = tile_random(t.id, seed=41).value.smoothstep(0.6, 0.72) * (0.45 + 0.55 * fbm(freq=6, octaves=6, gain=0.6, seed=42))
stone = mix(stone, mix("#6e3f24", "#a8683a", d.tone), rust)
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.008, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.12 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.55 * split) * face * 0.6))
