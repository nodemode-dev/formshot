# Crema Marfil, 1.5 m across: in a basketweave of pairs, warm cream with thin tan threads, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
@pixel(units=6, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 2)
    f = b * 2 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 2)
    return smoothstep(e, 0.0064, 0.0064 + 0.0112), 1 + n + 2 * (i + 6 * j), (a, f)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
line = warp(fbm(freq=4, octaves=9, gain=0.57, mode="ridged", seed=23), by=flow, amount=0.22).smoothstep(0.72, 1)
stone = palette(id=t.id, colors=[(0.0, "#d8c5a3"), (0.33, "#e3d3b5"), (0.67, "#ecdfc6"), (1.0, "#cfb892")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#b08e63", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
