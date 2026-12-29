# Yellow sandstone, 1.5 m across: in hexagons with a red line let into each, golden sand in faint beds, honed
veins = 0.6        # strength of the beds
gloss = 0.62       # polish of the surface
@pixel(units=1, out="height id uv ring")
def lay(x, y):
    best, id, ax, ay = 9, 0, 0, 0
    u, v = x * 5, y * 6
    for k in range(3):
        j = floor(v) - 1 + k
        o = 0.5 * (j % 2)
        i = floor(u - o)
        dx, dy = u - o - i - 0.5, (v - j - 0.5) * 0.866
        d = max(abs(dx), abs(dx) * 0.5 + abs(dy) * 0.866)
        if d < best:
            best, id, ax, ay = d, 1 + i % 5 + 5 * (j % 6), dx, dy
    e = (0.5 - best) / 5
    return smoothstep(e, 0.0016, 0.0066), id, (ax + 0.5, ay + 0.5), smoothstep(abs(best - 0.33), 0.034, 0.028)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
beds = warp(aniso_noise(scale=(2, 30), octaves=6, gain=0.62, seed=23), amount=0.012, freq=5, octaves=4, seed=24)
line = beds.smoothstep(0.52, 0.8) * 0.6
stone = palette(id=t.id, colors=[(0.0, "#c39a5a"), (0.33, "#d1ab6d"), (0.67, "#debd84"), (1.0, "#b3884a")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#94682f", (line * veins * 1.6).clamp())
stone = mix(stone, mix("#8d4632", "#a55b42", d.tone), t.ring)
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
