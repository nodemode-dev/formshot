# Blush finger tiles, 40 cm across: thin upright sticks with rounded fronts, glaze thin on the ridges, stacked in straight rows
uneven = 0.4       # how unevenly the sticks are set
@pixel(units=30, out="height id across")
def sticks(x, y):
    i, j = floor(x), floor(y / 6)
    jog = 0.1 * (rnd(i, j, 3) - 0.5)
    a, b = x - i - 0.5, y - 6 * j - 3 - jog
    e = -box(a, b, 0.45, 2.9, 0.12)
    return smoothstep(e, 0, 0.06) * (0.35 + 0.65 * sqrt(max(1 - (a / 0.46) ** 2, 0))), 1 + i + 30 * j, a
t    = sticks()
r    = tile_random(t.id, seed=2).value
flow = fbm(freq=18, octaves=6, gain=0.65, seed=3)
d    = fine_detail(id=t.id, size=0.02, specks=0.5, pits=0.3, seed=4)
face = t.height.smoothstep(0.02, 0.2)
glaze = ramp(0.45 * t.height + 0.3 * r + 0.3 * flow, [(0.1, "#a8695f"), (0.45, "#c98d80"), (0.8, "#dfb3a5"), (1, "#ead0c4")]) * (0.7 + 0.6 * d.tone)
grout = mix("#a49c94", "#c9c2ba", fbm(freq=120, octaves=4, gain=0.85, seed=5))
material(relief=0.016, tile_size=0.4, base=surface(albedo=mix(grout, glaze, face),
    roughness=mix(0.9, 0.14 + 0.2 * flow, face), height=0.85 * t.height + 0.25 * uneven * r * face + 0.03 * d.height))
