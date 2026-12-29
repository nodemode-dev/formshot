# Blue Bahia granite, 1.5 m across: in herringbone, cobalt clouds and cream drifts, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
@pixel(units=16, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 8
    if k < 4:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 7 - k, x - i, i, j - 7 + k, 1
    e = min(min(a, 4 - a), min(b, 1 - b))
    return smoothstep(e, 0.016, 0.016 + 0.024), 1 + o + 2 * ((s + 16) % 16 + 16 * ((t + 16) % 16)), (a / 4, b)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(fbm(freq=5, octaves=9, gain=0.66, seed=23), amount=0.06, freq=4, octaves=4, seed=24).smoothstep(0.56, 0.78) * 0.8
stone = palette(id=t.id, colors=[(0.0, "#2b4c80"), (0.33, "#4470a8"), (0.67, "#6d95c4"), (1.0, "#1f3560")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d9d3c0", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
