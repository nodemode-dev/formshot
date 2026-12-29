# Emperador marble, 1.5 m across: large square flags with small cream blocks at the corners, coffee brown with a net of cream threads, worn by feet
veins = 0.6        # strength of the veins
gloss = 0.5       # polish of the surface
@pixel(units=3, out="height id uv dot")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    p, q = floor(x + 0.5), floor(y + 0.5)
    c = 0.17 - abs(x - p) - abs(y - q)
    if c > 0:
        return smoothstep(c * 0.7, 0.005, 0.016), 50 + p % 3 + 3 * (q % 3), (0.5 + x - p, 0.5 + y - q), 1
    e = min(min(min(a, 1 - a), min(b, 1 - b)), 0 - c * 0.7)
    return smoothstep(e, 0.005, 0.016), 1 + i + 3 * j, (a, b), 0
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=23).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=24).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#3f2a20"), (0.33, "#5b3d2d"), (0.67, "#775340"), (1.0, "#8d6a53")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d9c3a3", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
stone = mix(stone, mix("#cdb893", "#e6d8bd", d.tone), t.dot)
joint = mix("#6b645a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.003, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.14 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
