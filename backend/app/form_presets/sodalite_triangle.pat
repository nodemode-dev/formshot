# Sodalite, 1.5 m across: in triangles, royal blue broken by white, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 6
    j = floor(v)
    b = v - j
    s = x * 6 - 0.5 * v
    i = floor(s)
    a = s - i
    up, e = 0, min(min(a, b), 1 - a - b)
    if a + b > 1:
        up, e = 1, min(min(1 - a, 1 - b), a + b - 1)
    return smoothstep(e, 0.0112, 0.0112 + 0.016), 1 + up + 2 * ((i + 4 * 6) % 6 + 6 * j), (a, b)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=23).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=24).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#1f2f66"), (0.33, "#2f4386"), (0.67, "#4a60a3"), (1.0, "#182450")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d6d3cb", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
