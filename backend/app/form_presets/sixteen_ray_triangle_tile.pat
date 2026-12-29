# Fan of narrow triangle tiles, 1 m across: long thin triangles meet in sixteen-rayed stars, pale lilac against aubergine, sharp and airy
vary = 0.35         # how much one tile differs from the next
pool = 0.5         # how cloudy the glaze is
shades = ["#b9a9c4", "#43264a"]
pieces = [(0, 0.3333, 0.0833), (1, 0.3333, 0.25)]
sides = [[(0, 1, 0, 1), (-1, 0, 0.5, 1), (0.4472, -0.8944, 0, 1)], [(-0.4472, 0.8944, 0, 1), (-1, 0, 0.5, 1), (0.7071, -0.7071, 0, 1)]]
@pixel(units=4, out="height id edge kind_color uv")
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
    me = 1 + (round(wx * 20) + 320) % 80 + 80 * ((round(wy * 20) + 320) % 80)
    return smoothstep(e, 0.005, 0.025), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r, q = tile_random(t.id, seed=451).value, tile_random(t.id, seed=77).value
flow = fbm(freq=14, octaves=6, gain=0.6, seed=591)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.22, seed=418)
face = t.height.smoothstep(0.02, 0.3)
rim  = t.height.smoothstep(1, 0.4) * face
glaze = t.kind_color * (1 + vary * (1.3 * r - 0.65) + 1.2 * pool * (flow - 0.5)) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#d9cfbd", 0.25 * rim)
grout = mix("#a8a297", "#cbc5b9", fbm(freq=110, octaves=4, gain=0.85, seed=284))
material(relief=0.006, tile_size=1, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.1 + 0.12 * flow + 0.05 * q, face),
    height=0.8 * t.height + (0.4 * (t.uv.x * (q - 0.5) + t.uv.y * (r - 0.5)) + 0.08 * q + 0.04 * flow) * face + 0.02 * d.height))
