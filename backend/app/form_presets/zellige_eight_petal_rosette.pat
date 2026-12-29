# Zellige rosette with eight petals, 70 cm across: ochre hearts in a ring of green petals and black kites, dense moorish cut work with thin joints
vary  = 0.3       # how much one piece differs from the next
chips = 0.22       # bare clay along the edges
shades = ["#c98f2e", "#e4dcc8", "#1d6b4a", "#2b2a2c", "#d8cfb8", "#8c3b24"]
pieces = [(0, 0, 0), (1, 0.2012, 0.0833), (2, 0.2256, 0.2256), (4, 0.319, 0), (3, 0.5, 0.1869), (5, 0.5, 0.5), (3, 0.5, 0.1869)]
sides = [[(-0.9239, -0.3827, 0.1913, 1)], [(0.9239, 0.3827, -0.1913, 1), (-0.9239, 0.3827, 0.1913, 1), (-0.3827, -0.9239, 0.1913, 1)], [(0.3827, 0.9239, -0.1913, 1), (-0.9239, 0.3827, 0.1913, 1)], [(0.9239, -0.3827, -0.1913, 1), (-0.3827, -0.9239, 0.1913, 1)], [(-0.7071, -0.7071, 0.5, 0), (0.9239, -0.3827, -0.1913, 1), (0.3827, 0.9239, -0.1913, 1)], [(0, 1, -0.3536, 1)], [(0.7071, 0.7071, -0.5, 0), (0, -1, 0.3536, 1)]]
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
    return smoothstep(e, 0.005, 0.025), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r, a, b = tile_random(t.id, seed=884).value, tile_random(t.id, seed=606).value, tile_random(t.id, seed=576).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=849)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=603)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=181) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=759))
lean  = 0.35 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
