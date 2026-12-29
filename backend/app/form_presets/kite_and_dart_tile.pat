# Kite and dart tile, 1.1 m across: plump kites and arrow-like darts, row leaning against row, ochre, brick and smoke blue handmade tiles
vary  = 0.5       # how much one piece differs from the next
chips = 0.25       # bare clay along the edges
shades = ["#c39a55", "#a9553a", "#2f4350", "#6d8088"]
pieces = [(0, 0.4878, 0.3544), (2, 0.9818, 0.7133), (2, 0.9818, 0.7133), (1, 0.8212, 1.3055), (3, 0.3273, 1.6643), (3, 0.3273, 1.6643)]
sides = [[(0, 1, 0, 1), (-0.9511, -0.309, 0.9511, 1), (-0.5878, -0.809, 0.9511, 1), (0.9511, -0.309, 0, 1)], [(0.9511, 0.309, -0.9511, 1), (-0.9511, 0.309, 0.9511, 1), (0.5878, -0.809, 0, 0)], [(-0.5878, 0.809, 0, 0), (0, -1, 0.9511, 1), (0.5878, 0.809, -0.9511, 1)], [(0.5878, -0.809, 0.9511, 1), (0.9511, -0.309, 0, 1), (0, 1, -0.9511, 1), (-0.9511, -0.309, 1.5388, 1)], [(0.9511, 0.309, -0.5878, 1), (-0.9511, 0.309, 0, 1), (-0.5878, -0.809, 1.5388, 0)], [(0, -1, 1.9021, 1), (0.5878, 0.809, -1.5388, 0), (-0.5878, 0.809, -0.9511, 1)]]
@pixel(units=6, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 0.951057
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 1 * round((x - ox) / 1)
        qy = y - 1.9021 * round((y - oy) / 1.9021)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 480) % 120 + 120 * ((round(wy * 20) + 456) % 114)
    return smoothstep(e, 0.022, 0.082), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r, a, b = tile_random(t.id, seed=654).value, tile_random(t.id, seed=212).value, tile_random(t.id, seed=26).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=583)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=181)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=331) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=881))
lean  = 0.15 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=1.1, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
