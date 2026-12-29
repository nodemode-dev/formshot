# Tunisian simple stitch, 12 cm across: upright bars standing in a grid over level chains, dense afghan-hook fabric in raspberry and grey
fluffy = 0.3       # loose fibres
@pixel(units=14, out="height id ply color")
def hook(x, y):
    x, y = (x + 0.2) % 14, (y + 0.4) % 14
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    d = (a + 0.14 * sin(3.14159 * b)) / 0.19
    col = "#a83d5c" if j % 4 < 2 else "#8e9095"
    if abs(d) < 1:
        z = 0.38 + 0.6 * sqrt(1 - d * d) * (0.8 + 0.2 * cos(6.2832 * b)) - 0.5 * smoothstep(abs(b), 0.4, 0.52)
        if z > 0.4:
            return z, 1 + i % 14 + 14 * j, sin(12 * b + 3 * d), col
    v = b + 0.16 * cos(6.2832 * a)
    m = floor(v * 2 + 1)
    f = (v * 2 + 1 - m - 0.5) / 0.52
    return 0.42 * sqrt(max(1 - f * f, 0)) + 0.06, 900 + i % 14 + 14 * j + 300 * m, sin(12 * a + 3 * f), col
k    = hook()
r    = tile_random(k.id, seed=192).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=622)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=852)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=794)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.12, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
