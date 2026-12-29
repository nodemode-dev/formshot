# Rows of squares and triangles, 1.3 m across: courses of square quarry tiles between zigzag courses of triangles, red, buff and black clay
worn = 0.4         # how far feet have paled it
vary = 0.4         # how much one piece differs from the next
shades = ["#96472f", "#cba877", "#34312f"]
pieces = [(0, 0.5, 0.5), (1, 0.5, 1.2887), (2, 1, 1.5774), (0, 1, 2.366), (2, 1, 3.1547), (1, 1.5, 3.4434)]
sides = [[(0, 1, 0, 1), (-1, 0, 1, 1), (0, -1, 1, 1), (1, 0, 0, 1)], [(0, 1, -1, 1), (-0.866, -0.5, 1.366, 1), (0.866, -0.5, 0.5, 1)], [(-0.866, 0.5, 0.366, 1), (0, -1, 1.866, 1), (0.866, 0.5, -1.366, 1)], [(0, 1, -1.866, 1), (-1, 0, 1.5, 1), (0, -1, 2.866, 1), (1, 0, -0.5, 1)], [(0, 1, -2.866, 1), (-0.866, -0.5, 2.7321, 1), (0.866, -0.5, 1, 1)], [(-0.866, 0.5, -0.134, 1), (0, -1, 3.7321, 1), (0.866, 0.5, -2.7321, 1)]]
@pixel(units=7, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 1.066300
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 1 * round((x - ox) / 1)
        qy = y - 3.7321 * round((y - oy) / 3.7321)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 560) % 140 + 140 * ((round(wy * 20) + 596) % 149)
    return smoothstep(e, 0.02, 0.07), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=610).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=280)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=422).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.004, tile_size=1.3, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.7 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
