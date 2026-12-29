# Voxel desert, 12 m across: dunes in thin steps of square columns, buff on the tops and rust in the shade, single cactus green cubes
@helper
def top(i, j):
    a, b = i % 40, j % 40
    return floor(11 * clamp(0.5 + 0.34 * sin(6.2832 * (b / 40 * 2 + a / 40) + 1.6 * noise(a + 0.5, b + 0.5, 16, 16, 671)) + 0.16 * noise(a + 0.5, b + 0.5, 9, 9, 672), 0, 0.99)) / 11 + 0.16 * (rnd(a, b, 673) > 0.99)
@pixel(units=40, out="height id side a b")
def vox(x, y):
    x, y = x + 0.5, y + 0.5
    i, j = floor(x), floor(y)
    t = top(i, j)
    a, b = x - i, y - j
    s = 0
    s = max(s, (top(i - 1, j) > t) * smoothstep(a, 0.35, 0.0))
    s = max(s, (top(i, j - 1) > t) * smoothstep(b, 0.35, 0.0))
    l = max((top(i - 1, j) < t) * smoothstep(a, 0.09, 0.05), (top(i, j - 1) < t) * smoothstep(b, 0.09, 0.05))
    return t, 1 + i % 40 + 40 * (j % 40), s, l, max(abs(a - 0.5), abs(b - 0.5))
s    = vox()
heat = 0.4         # redness of the sand
r    = tile_random(s.id, seed=674).value
fine = fbm(freq=100, octaves=3, gain=0.85, seed=675)
sand = mix(mix("#d9b878", "#efd79c", s.height), mix("#cc8450", "#eab070", s.height), heat) * (0.88 + 0.14 * r + 0.1 * fine)
col  = mix(sand, "#9a5a40", s.side * 0.6)
col  = mix(col, "#f0e6be", s.a * 0.7)
material(relief=0.06, tile_size=12.0, base=surface(albedo=col, roughness=0.9 - 0.06 * fine, height=s.height))
