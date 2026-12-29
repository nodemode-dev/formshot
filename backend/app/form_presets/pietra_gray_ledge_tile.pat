# Pietra grey, 1.5 m across: in long thin strips, half staggered, charcoal with single white strokes, left rough
veins = 0.6        # strength of the veins
gloss = 0.2       # polish of the surface
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 12
    j = floor(v)
    u = x * 2 + 0.5 * (j % 2)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 2, min(b, 1 - b) / 12) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.0013, 0.0039), 1 + i % 2 + 2 * j, (a, b)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=47)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=61) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=62) - 0.5)
band = warp(waves(shape="triangle", freq=(1, 2)), by=flow, amount=0.45)
line = max((1 - 11 * abs(band - 0.5)).clamp() * fbm(freq=6, octaves=7, gain=0.65, seed=63).smoothstep(0.28, 0.55), 0.6 * warp(fbm(freq=5, octaves=8, gain=0.55, mode="ridged", seed=64), by=flow, amount=0.2).smoothstep(0.82, 1))
stone = palette(id=t.id, colors=[(0.0, "#3e3f41"), (0.33, "#4a4b4e"), (0.67, "#57595c"), (1.0, "#353638")], size=0.16, speckle=0.3, seed=49) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#e0ddd6", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=42).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=69)) * face * 0.6))
