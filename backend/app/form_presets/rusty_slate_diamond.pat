# Rusty slate, 1.5 m across: in long diamonds, grey layers stained with ochre and rust, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
@pixel(units=1, out="height id uv")
def lay(x, y):
    u, v = x * 5, y * 3
    i, j = floor(u + v), floor(u - v)
    a, b = u + v - i, u - v - j
    e = min(min(a, 1 - a), min(b, 1 - b))
    cx, cy = round((i + j + 1) + 2 * 5) % (2 * 5), round((i - j) + 2 * 3) % (2 * 3)
    return smoothstep(e, 0.016, 0.016 + 0.024), 1 + cx + 2 * 5 * cy, (a, b)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=23), amount=0.07, freq=4, octaves=4, seed=24).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=5, octaves=7, gain=0.56, mode="ridged", seed=26), amount=0.05, freq=5, octaves=3, seed=27)
stone = palette(id=t.id, colors=[(0.0, "#5a544c"), (0.33, "#8a5a36"), (0.67, "#6e655a"), (1.0, "#a3703f")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#3f3b38", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.55 * split) * face * 0.35))
