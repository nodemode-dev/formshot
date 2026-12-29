# Hopscotch tile in three sizes, 1.6 m across: big, middle and small squares step round one another, porcelain in slate, fog and rust
worn = 0.15         # how far feet have paled it
vary = 0.4         # how much one piece differs from the next
shades = ["#585f64", "#a7a69f", "#8a5a43", "#cfcabd"]
pieces = [(1, 1.5, 1.5), (2, 4, 1), (2, 6, 1), (3, 3.5, 2.5), (1, 5.5, 3.5), (0, 2, 5), (2, 5, 6), (3, 6.5, 5.5), (3, 6.5, 6.5)]
sides = [[(0, 1, 0, 1), (-1, 0, 3, 1), (0, -1, 3, 1), (1, 0, 0, 1)], [(0, 1, 0, 1), (-1, 0, 5, 1), (0, -1, 2, 1), (1, 0, -3, 1)], [(0, 1, 0, 1), (-1, 0, 7, 1), (0, -1, 2, 1), (1, 0, -5, 1)], [(0, 1, -2, 1), (-1, 0, 4, 1), (0, -1, 3, 1), (1, 0, -3, 1)], [(0, 1, -2, 1), (-1, 0, 7, 1), (0, -1, 5, 1), (1, 0, -4, 1)], [(0, 1, -3, 1), (-1, 0, 4, 1), (0, -1, 7, 1), (1, 0, 0, 1)], [(0, 1, -5, 1), (-1, 0, 6, 1), (0, -1, 7, 1), (1, 0, -4, 1)], [(0, 1, -5, 1), (-1, 0, 7, 1), (0, -1, 6, 1), (1, 0, -6, 1)], [(0, 1, -6, 1), (-1, 0, 7, 1), (0, -1, 7, 1), (1, 0, -6, 1)]]
@pixel(units=2, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x * 7, y * 7.000000
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 7 * round((x - ox) / 7)
        qy = y - 7 * round((y - oy) / 7)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 1120) % 280 + 280 * ((round(wy * 20) + 1120) % 280)
    return smoothstep(e, 0.03, 0.1), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=792).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=274)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=764).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.003, tile_size=1.6, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.5 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
