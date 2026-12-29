# Siena yellow marble, 1.5 m across: nearly square, stacked in straight rows, egg-yolk yellow with violet-brown threads, left rough
veins = 0.6        # strength of the veins
gloss = 0.2       # polish of the surface
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 7
    j = floor(v)
    u = x * 5 + 0 * (j % 1)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 5, min(b, 1 - b) / 7) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.0016, 0.0051), 1 + i % 5 + 5 * j, (a, b)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=47)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=61) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=62) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=63).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=64).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=65).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#c98f2f"), (0.33, "#d9a548"), (0.67, "#e6bd6c"), (1.0, "#b67a20")], size=0.16, speckle=0.3, seed=49) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6d4a3a", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=42).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=69)) * face * 0.6))
