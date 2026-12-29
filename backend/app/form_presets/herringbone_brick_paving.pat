# Brick paving in herringbone, 1.6 m across: worn stock pavers on edge, sand and weeds in the joints, tread polish
weeds = 0.3        # green in the joints
@pixel(units=16, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 4
    if k < 2:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 3 - k, x - i, i, j - 3 + k, 1
    e = min(min(a, 2 - a), min(b, 1 - b)) + 0.03 * fbm(x, y, 0.4, 0.4, 3) - 0.02
    return smoothstep(e, 0.01, 0.13), 1 + o + 2 * ((s + 16) % 16 + 16 * ((t + 16) % 16)), (a / 2, b)
t    = lay()
q    = tile_random(t.id, seed=2).value
d    = fine_detail(id=t.id, size=0.03, specks=0.5, pits=0.45, cracks=0.25, seed=4)
clay = palette(id=t.id, colors=[(0, "#8c4b36"), (0.35, "#a4614a"), (0.6, "#7a4538"), (0.8, "#b5795c"), (1, "#5f4540")], size=0.09, speckle=0.4, seed=5) * (0.5 + d.tone)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=6)
grow = (soft - 0.72 + 0.4 * weeds).smoothstep(0, 0.1)
sand = mix(mix("#75664f", "#a39375", d.tint), "#5c6b2e", grow)
face = t.height.smoothstep(0.1, 0.4)
material(relief=0.014, tile_size=1.6, base=surface(albedo=mix(sand, clay, face), roughness=mix(0.95, 0.76 - 0.15 * soft, face), height=t.height * (0.65 + 0.25 * q) + 0.1 * d.height + 0.06 * grow * (1 - face)))
