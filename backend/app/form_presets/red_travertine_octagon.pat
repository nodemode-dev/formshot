# Red travertine, 1.5 m across: in octagons with small dots between, brick-red beds with open pores, polished
veins = 0.6        # strength of the beds
gloss = 0.9       # polish of the surface
@pixel(units=6, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    c = 1 - abs(a) - abs(b) - 0.27
    e = min(0.5 - max(abs(a), abs(b)), c * 0.7071)
    if c < 0:
        ci, cj = floor(x + 0.5) % 6, floor(y + 0.5) % 6
        return smoothstep(-c * 0.7071, 0.0096, 0.0096 + 0.0128), 1000 + ci + 6 * cj, (0.5, 0.5)
    return smoothstep(e, 0.0096, 0.0096 + 0.0128), 1 + i + 6 * j, (a + 0.5, b + 0.5)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
beds = warp(aniso_noise(scale=(2, 30), octaves=6, gain=0.62, seed=23), amount=0.012, freq=5, octaves=4, seed=24)
line = beds.smoothstep(0.52, 0.8) * 0.6
stone = palette(id=t.id, colors=[(0.0, "#9a5a3f"), (0.33, "#b06d4d"), (0.67, "#c48662"), (1.0, "#84492f")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#e0bd98", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height - 0.5 * fbm(freq=40, octaves=5, gain=0.7, seed=28).smoothstep(0.62, 0.72) * beds.smoothstep(0.5, 0.7)) * face * 0.35))
