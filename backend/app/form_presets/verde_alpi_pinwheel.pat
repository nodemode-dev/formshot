# Green Alpi marble, 1.5 m across: in a pinwheel of large and small squares, dark green crushed and healed with white, worn by feet
veins = 0.6        # strength of the veins
gloss = 0.5       # polish of the surface
@pixel(units=10, out="height id uv")
def lay(x, y):
    m0, n0 = floor((2 * x + y) / 5), floor((2 * y - x) / 5)
    for m in range(4):
        for n in range(4):
            ox, oy = 2 * (m0 + m - 2) - (n0 + n - 2), (m0 + m - 2) + 2 * (n0 + n - 2)
            for s in (2, 1):
                px, py = x - ox - 2 * (s == 1), y - oy
                if px >= 0 and px < s and py >= 0 and py < s:
                    e = min(min(px, s - px), min(py, s - py))
                    return smoothstep(e, 0.0112, 0.0112 + 0.016), 1 + (ox + 40) % 10 + 10 * ((oy + 40) % 10) + 200 * (s == 1), (px / s, py / s)
    return 0, 0, (0.5, 0.5)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=23).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=24).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#1f3a30"), (0.33, "#2c4f41"), (0.67, "#3d6553"), (1.0, "#172c25")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a9c7b4", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6b645a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.003, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.14 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
