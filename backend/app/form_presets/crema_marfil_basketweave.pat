# Crema Marfil, 1.5 m across: fine basketweave mosaic with dark brown squares between, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
@pixel(units=24, out="height id uv mid")
def lay(x, y):
    i, j = floor(x / 3), floor(y / 3)
    a, b = x - 3 * i, y - 3 * j
    if (i + j) % 2 > 0.5:
        a = 3 - a
    k, p, q, w, h = 4, a - 1, b - 1, 1, 1
    if a < 2 and b < 1:
        k, p, q, w, h = 0, a, b, 2, 1
    elif a >= 2 and b < 2:
        k, p, q, w, h = 1, b, a - 2, 2, 1
    elif a >= 1 and b >= 2:
        k, p, q, w, h = 2, a - 1, b - 2, 2, 1
    elif a < 1 and b >= 1:
        k, p, q, w, h = 3, b - 1, a, 2, 1
    e = min(min(p, w - p), min(q, h - q))
    return smoothstep(e, 0.03, 0.07), 1 + k + 5 * (i + 8 * j), (p / w, q / h), k == 4
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
line = warp(fbm(freq=4, octaves=9, gain=0.57, mode="ridged", seed=23), by=flow, amount=0.22).smoothstep(0.72, 1)
stone = palette(id=t.id, colors=[(0.0, "#d8c5a3"), (0.33, "#e3d3b5"), (0.67, "#ecdfc6"), (1.0, "#cfb892")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#b08e63", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
stone = mix(stone, mix("#3f2a20", "#5b3d2d", d.tone), t.mid)
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
