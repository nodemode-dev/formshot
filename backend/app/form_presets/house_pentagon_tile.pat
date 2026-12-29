# House-shaped tile, 90 cm across: little gabled houses standing and hanging in rows, chalk white, clay pink and grey
vary = 0.3         # how much one tile differs from the next
pool = 0.5         # how cloudy the glaze is
shades = ["#d6cfc0", "#b9806a", "#77736d", "#2f4a52"]
pieces = [(0, 0.5, 0.6827), (1, 1, 2.0173), (2, 0.5, -0.6827), (3, 1, 3.3827)]
sides = [[(0, 1, 0, 1), (-1, 0, 1, 1), (-0.7071, -0.7071, 1.4849, 1), (0.7071, -0.7071, 0.7778, 1), (1, 0, 0, 1)], [(0.7071, 0.7071, -1.4849, 1), (-0.7071, 0.7071, -0.0707, 1), (-1, 0, 1.5, 1), (0, -1, 2.7, 1), (1, 0, -0.5, 1)], [(0.7071, 0.7071, 0.7778, 1), (-0.7071, 0.7071, 1.4849, 1), (-1, 0, 1, 1), (0, -1, 0, 1), (1, 0, 0, 1)], [(0, 1, -2.7, 1), (-1, 0, 1.5, 1), (-0.7071, -0.7071, 3.7477, 1), (0.7071, -0.7071, 2.3335, 1), (1, 0, -0.5, 1)]]
@pixel(units=6, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 0.900000
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 1 * round((x - ox) / 1)
        qy = y - 5.4 * round((y - oy) / 5.4)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 480) % 120 + 120 * ((round(wy * 20) + 432) % 108)
    return smoothstep(e, 0.03, 0.1), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r, q = tile_random(t.id, seed=571).value, tile_random(t.id, seed=805).value
flow = fbm(freq=14, octaves=6, gain=0.6, seed=391)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.22, seed=746)
face = t.height.smoothstep(0.02, 0.3)
rim  = t.height.smoothstep(1, 0.4) * face
glaze = t.kind_color * (1 + vary * (1.3 * r - 0.65) + 1.2 * pool * (flow - 0.5)) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#d9cfbd", 0.25 * rim)
grout = mix("#a8a297", "#cbc5b9", fbm(freq=110, octaves=4, gain=0.85, seed=420))
material(relief=0.008, tile_size=0.9, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.1 + 0.12 * flow + 0.05 * q, face),
    height=0.8 * t.height + (0.4 * (t.uv.x * (q - 0.5) + t.uv.y * (r - 0.5)) + 0.08 * q + 0.04 * flow) * face + 0.02 * d.height))
