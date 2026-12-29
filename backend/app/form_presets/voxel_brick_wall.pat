# Voxel brick, 2 m across: chunky brick built from small cubes, single cubes missing or proud, mortar cubes set back
gone = 0.3         # cubes missing
@pixel(units=48, out="height id br e")
def wall(x, y):
    x, y = x + 0.5, y + 2.5
    i, j = floor(x) % 48, floor(y) % 48
    row = floor(j / 6)
    c = j % 6
    ii = (i + 6 * (row % 2)) % 48
    col_ = floor(ii / 12)
    a = ii % 12
    b = (c < 5) * (a < 11)
    k = 1 + col_ + 4 * row
    z = 0.6 + 0.12 * floor(3 * rnd(k, 1, 681)) / 2 + 0.07 * floor(3 * rnd(i, j, 682))
    z -= 0.3 * (rnd(i, j, 683) < 0.12 * gone * (1 + 3 * (a == 0 or a == 10 or c == 0 or c == 4)))
    if b < 0.5:
        z = 0.16 + 0.07 * floor(3 * rnd(i, j, 684))
        k = 0
    fx, fy = x - floor(x), y - floor(y)
    return z, k, 1 + i + 48 * j, max(abs(fx - 0.5), abs(fy - 0.5))
s    = wall()
r, q = tile_random(s.id, seed=685).value, tile_random(s.br, seed=686).value
fine = fbm(freq=80, octaves=3, gain=0.8, seed=687)
br   = ramp(r, [(0, "#b0483a"), (0.3, "#c65c44"), (0.6, "#983c36"), (0.85, "#d27a56")], interpolation="constant")
on   = (s.height - 0.3).smoothstep(0, 0.01)
material(relief=0.045, tile_size=2.0, base=surface(albedo=mix(mix("#a89c8c", "#c4b8a4", q), br * (0.78 + 0.4 * q), on) * (0.94 + 0.1 * fine), roughness=0.84 + 0.08 * fine, height=s.height - 0.05 * s.e.smoothstep(0.43, 0.49)))
