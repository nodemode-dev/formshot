# Statuario marble, 1.5 m across: in long diamonds, clean white with bold slate veins, polished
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
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
band = warp(waves(shape="triangle", freq=(1, 2)), by=flow, amount=0.45)
line = max((1 - 11 * abs(band - 0.5)).clamp() * fbm(freq=6, octaves=7, gain=0.65, seed=23).smoothstep(0.28, 0.55), 0.6 * warp(fbm(freq=5, octaves=8, gain=0.55, mode="ridged", seed=24), by=flow, amount=0.2).smoothstep(0.82, 1))
stone = palette(id=t.id, colors=[(0.0, "#e2e1de"), (0.33, "#eeedea"), (0.67, "#f3f2ef"), (1.0, "#d6d6d4")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6f757c", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
