# Raised strapwork tile with twelve-fold rosettes, 1.5 m across: buff clay ribbons drawn over green and amber glaze, rosettes with twelve narrow petals, dome and iwan work
ribbon = 0.022       # width of the ribbon (0.011 to 0.033)
vary = 0.35         # how much one field differs from the next
shades = ["#1e6a55", "#c08a30", "#26343d", "#a5482d"]
pieces = [(1, 0, 0), (0, 0.1314, 0.0352), (2, 0.1332, 0.0769), (0, 0.1538, 0), (1, 0.1884, 0.0505), (3, 0.2693, 0.1555), (0, 0.311, 0), (0, 0.5, 0.1215), (0, 0.5, 0.1215), (0, 0.5, 0.2887)]
sides = [[(-0.9659, -0.2588, 0.1294, 1)], [(0.9659, 0.2588, -0.1294, 1), (-0.9659, 0.2588, 0.1294, 1), (-0.7071, -0.7071, 0.1294, 1)], [(0.7071, 0.7071, -0.1294, 1), (-0.9659, 0.2588, 0.1294, 1)], [(0.9659, -0.2588, -0.1294, 1), (-0.7071, -0.7071, 0.1294, 1)], [(0.9659, -0.2588, -0.1294, 1), (0.7071, 0.7071, -0.1294, 1), (-0.7071, 0.7071, 0.1294, 1), (-0.2588, -0.9659, 0.1294, 1)], [(0.2588, 0.9659, -0.1294, 1), (-0.7071, 0.7071, 0.1294, 1)], [(0.7071, -0.7071, -0.1294, 1), (-0.2588, -0.9659, 0.1294, 1)], [(-0.866, -0.5, 0.5, 0), (0.7071, -0.7071, -0.1294, 1), (0.2588, 0.9659, -0.1294, 1)], [(0.2588, -0.9659, 0.1294, 1), (0.866, 0.5, -0.5, 0)], [(-0.2588, 0.9659, -0.1294, 1)]]
@pixel(units=5, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 1.039230
    i, j = floor(x), 2 * floor(y / 1.7320508)
    px, py = x - i - 0.5, y - 0.8660254 * j - 0.8660254
    if abs(px) * 0.5 + abs(py) * 0.8660254 > 0.5:
        i, j = i + (px > 0) - 0.5, j + 1 - 2 * (py < 0)
        px, py = x - i - 0.5, y - 0.8660254 * j - 0.8660254
    ax, ay = abs(px), abs(py)
    q2 = max(0, ay * 0.5 - ax * 0.8660254)
    ax, ay = ax + 1.7320508 * q2, ay - q2
    q1 = max(0, ay * 0.8660254 - ax * 0.5)
    ax, ay = ax + q1, ay - 1.7320508 * q1
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * ax + ny * ay + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, cx, cy = inside, real, c, ox, oy
    if q1 > 0:
        cx, cy = cx * 0.5 + cy * 0.8660254, cx * 0.8660254 - cy * 0.5
    if q2 > 0:
        cx, cy = cy * 0.8660254 - cx * 0.5, cx * 0.8660254 + cy * 0.5
    cx, cy = cx * (1 - 2 * (px < 0)), cy * (1 - 2 * (py < 0))
    wx, wy = i + 0.5 + cx, 0.8660254 * j + 0.8660254 + cy
    me = 1 + (round(wx * 20) + 400) % 100 + 100 * ((round(wy * 20) + 416) % 104)
    return smoothstep(e, 0.012, 0.042), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=609).value
pool = fbm(freq=18, octaves=5, gain=0.58, seed=807)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.15, seed=853)
band = t.edge.smoothstep(ribbon + 0.008, ribbon - 0.004)
rand = t.edge.smoothstep(ribbon + 0.028, ribbon + 0.014)
crest = (1 - (t.edge / ribbon).clamp(0, 1).pow(2)) * band
field = t.kind_color * (1 + vary * (1.4 * r - 0.7) + 0.7 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
cloth = mix("#a98c66", "#cdb189", 0.5 * pool + 0.5 * d.tint)
material(relief=0.006, tile_size=1.5, base=surface(albedo=mix(mix(field, "#3b2b20", 0.8 * rand), cloth, band),
    roughness=0.08 + 0.14 * pool + 0.12 * band + 0.1 * rand * (1 - band), height=0.5 * band + 0.35 * crest + 0.1 * pool * (1 - band) + 0.03 * d.height - 0.06 * d.pits))
