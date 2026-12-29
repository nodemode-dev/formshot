# Zellige of twelve pointed stars, 1.2 m across: stars on a honeycomb plan with three-armed pieces between, saffron and deep green on white, courtyard wall
vary  = 0.3       # how much one piece differs from the next
chips = 0.3       # bare clay along the edges
shades = ["#1c5c47", "#ddd5c2", "#c9912f", "#b04a2c"]
pieces = [(1, 0.5, 0.1215), (0, 0, 0), (0, 0, 0), (1, 0.5, 0.1215), (2, 0.5, 0.2887)]
sides = [[(-0.866, -0.5, 0.5, 0), (0.7071, -0.7071, -0.1294, 1), (0.2588, 0.9659, -0.1294, 1)], [(-0.2588, 0.9659, 0, 0), (-0.7071, 0.7071, 0.1294, 1)], [(-0.2588, -0.9659, 0.1294, 1), (0.2588, -0.9659, 0, 0)], [(0.2588, -0.9659, 0.1294, 1), (0.866, 0.5, -0.5, 0)], [(-0.2588, 0.9659, -0.1294, 1)]]
@pixel(units=7, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 0.989743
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
    me = 1 + (round(wx * 20) + 560) % 140 + 140 * ((round(wy * 20) + 556) % 139)
    return smoothstep(e, 0.006, 0.03), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r, a, b = tile_random(t.id, seed=842).value, tile_random(t.id, seed=736).value, tile_random(t.id, seed=254).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=875)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=337)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=583) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=181))
lean  = 0.35 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
