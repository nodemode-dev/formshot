# Raised strapwork tile with eight pointed stars, 80 cm across: white ribbons cross over deep blue and turquoise glaze pools, carved and glazed star lattice
ribbon = 0.036       # width of the ribbon (0.018 to 0.054)
vary = 0.35         # how much one field differs from the next
shades = ["#1c3c7c", "#20858f", "#b9862c", "#1c3c7c"]
pieces = [(1, 0, 0), (0, 0.2845, 0.2845), (2, 0.4024, 0), (0, 0.5, 0.2102), (0, 0.5, 0.2102), (3, 0.5, 0.5)]
sides = [[(-1, 0, 0.3536, 1), (-0.7071, -0.7071, 0.3536, 1)], [(0.7071, 0.7071, -0.3536, 1), (-1, 0, 0.3536, 1)], [(1, 0, -0.3536, 1), (-0.7071, -0.7071, 0.3536, 1)], [(-0.7071, -0.7071, 0.5, 0), (1, 0, -0.3536, 1), (0.7071, 0.7071, -0.3536, 1)], [(0, -1, 0.3536, 1), (0.7071, 0.7071, -0.5, 0)], [(0, 1, -0.3536, 1)]]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    ax, ay = abs(px), abs(py)
    turn = ay > ax
    if turn:
        ax, ay = ay, ax
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * ax + ny * ay + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, cx, cy = inside, real, c, ox, oy
    if turn:
        cx, cy = cy, cx
    cx, cy = cx * (1 - 2 * (px < 0)), cy * (1 - 2 * (py < 0))
    wx, wy = i + 0.5 + cx, j + 0.5 + cy
    me = 1 + (round(wx * 20) + 240) % 60 + 60 * ((round(wy * 20) + 240) % 60)
    return smoothstep(e, 0.012, 0.042), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=35).value
pool = fbm(freq=18, octaves=5, gain=0.58, seed=813)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.15, seed=495)
band = t.edge.smoothstep(ribbon + 0.008, ribbon - 0.004)
rand = t.edge.smoothstep(ribbon + 0.028, ribbon + 0.014)
crest = (1 - (t.edge / ribbon).clamp(0, 1).pow(2)) * band
field = t.kind_color * (1 + vary * (1.4 * r - 0.7) + 0.7 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
cloth = mix("#cfc8b6", "#e6e0d1", 0.5 * pool + 0.5 * d.tint)
material(relief=0.006, tile_size=0.8, base=surface(albedo=mix(mix(field, "#2a2f38", 0.8 * rand), cloth, band),
    roughness=0.08 + 0.14 * pool + 0.12 * band + 0.1 * rand * (1 - band), height=0.5 * band + 0.35 * crest + 0.1 * pool * (1 - band) + 0.03 * d.height - 0.06 * d.pits))
