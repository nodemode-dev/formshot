# Black granite, 1.5 m across: in long pointed pickets laid level, each with a pale line let in, even fine black grain, polished
veins = 0.7        # strength of the specks
gloss = 0.9       # polish of the surface
@pixel(units=1, out="height id uv line")
def lay(x, y):
    x, y = y, x
    best, id, ax, ay = 9, 0, 0, 0
    u, v = x * 10, y * 4
    for k in range(3):
        j = floor(v) - 1 + k
        o = 0.5 * (j % 2)
        i = floor(u - o)
        dx, dy = u - o - i - 0.5, (v - j - 0.5) * 2.6
        d = max(abs(dx), abs(dx) * 0.5 + abs(dy) * 0.5 - 0.4)
        if d < best:
            best, id, ax, ay = d, 1 + (i + 10) % 10 + 10 * ((j + 4) % 4), dx, dy
    return smoothstep(0.5 - best, 0.02, 0.07), id, (ay / 3.2 + 0.5, ax + 0.5), smoothstep(abs(best - 0.3), 0.035, 0.02)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
g1   = worley(scale=80, bend=0.6, seed=23)
g2   = worley(scale=140, bend=0.6, seed=24)
line = max((0.07 - tile_random(g1.id, seed=25).value).smoothstep(0, 0.01), 0.5 * tile_random(g2.id, seed=26).value.smoothstep(0.55, 1))
stone = palette(id=t.id, colors=[(0.0, "#222325"), (0.33, "#2b2c2f"), (0.67, "#353639"), (1.0, "#1d1e20")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#5d5f63", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
stone = mix(stone, "#a59f92", t.line)
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
