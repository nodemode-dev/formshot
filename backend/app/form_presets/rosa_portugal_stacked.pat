# Rose Portugal marble, 1.5 m across: stacked in straight rows, thick and thin in turn, soft rose with plum threads, left rough
veins = 0.6        # strength of the veins
gloss = 0.2       # polish of the surface
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 4
    j = floor(v)
    f, k, h = (v - j) / 0.72, 0, 0.18
    if v - j > 0.72:
        f, k, h = (v - j - 0.72) / 0.28, 1, 0.07
    u = x * 3
    i = floor(u)
    a = u - i
    e = min(min(a, 1 - a) / 3, min(f, 1 - f) * h) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.0016, 0.0048), 1 + i % 3 + 3 * k + 6 * j, (a, f)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
line = warp(fbm(freq=4, octaves=9, gain=0.57, mode="ridged", seed=23), by=flow, amount=0.22).smoothstep(0.72, 1)
stone = palette(id=t.id, colors=[(0.0, "#d3a598"), (0.33, "#e0b9ab"), (0.67, "#ebcdc0"), (1.0, "#c48f82")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#9a6a72", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=29)) * face * 0.6))
