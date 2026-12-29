# Hexagon and triangle tile, 70 cm across: white hexagons point to point with glossy bottle green triangles between, art school corridor
vary = 0.3         # how much one tile differs from the next
pool = 0.5         # how cloudy the glaze is
shades = ["#ddd9cc", "#1d4a38"]
pieces = [(0, 0, 0), (1, 0.5, 0.2887)]
sides = [[(-0.866, -0.5, 0.433, 1)], [(0, 1, -0.1443, 1)]]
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
r, q = tile_random(t.id, seed=841).value, tile_random(t.id, seed=351).value
flow = fbm(freq=14, octaves=6, gain=0.6, seed=701)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.22, seed=284)
face = t.height.smoothstep(0.02, 0.3)
rim  = t.height.smoothstep(1, 0.4) * face
glaze = t.kind_color * (1 + vary * (1.3 * r - 0.65) + 1.2 * pool * (flow - 0.5)) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#d9cfbd", 0.25 * rim)
grout = mix("#a8a297", "#cbc5b9", fbm(freq=110, octaves=4, gain=0.85, seed=434))
material(relief=0.006, tile_size=0.7, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.1 + 0.12 * flow + 0.05 * q, face),
    height=0.8 * t.height + (0.4 * (t.uv.x * (q - 0.5) + t.uv.y * (r - 0.5)) + 0.08 * q + 0.04 * flow) * face + 0.02 * d.height))
