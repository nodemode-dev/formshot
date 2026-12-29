# Emperador marble, 1.5 m across: dark hexagons, each in a broad cream marble frame, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
@pixel(units=1, out="height id uv frame")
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
    return smoothstep(e, 0.0016, 0.0066) * smoothstep(abs(best - 0.36), 0.003, 0.012), id, (ax + 0.5, ay + 0.5), best > 0.36
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=23).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=24).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#3f2a20"), (0.33, "#5b3d2d"), (0.67, "#775340"), (1.0, "#8d6a53")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d9c3a3", (line * veins * 1.6).clamp())
stone = mix(stone, mix("#cdb893", "#e6d8bd", 0.5 * d.tone + 0.5 * flow.x + 0.25), t.frame)
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
