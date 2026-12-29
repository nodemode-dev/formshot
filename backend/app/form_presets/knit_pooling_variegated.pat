# Hand-dyed pooling knit, 28 cm across: one skein dyed in five colours, short bars line up into slanting flashes and argyle ghosts, hand-painted sock yarn
fluffy = 0.3       # loose fibres
wash   = 0.12       # faded in the wash
tone = ["#4f7f8b", "#d9c7a2", "#c4577a", "#6a4a86", "#e0a15a"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=48, out="height id ply color")
def knit(x, y):
    q = y * 64 / 48

    h, i, j, p = vee(x, q)
    i, j = i % 48, j % 64
    s = i if j % 2 < 1 else 0 - i
    a = (s + 9 * j + 14 * sin(6.2832 * j / 64) + 1.5 * sin(6.2832 * (3 * i / 48 + 4 * j / 64)) + 1.2 * noise(x, y, 6, 6, 77)) % 24
    c = 0
    if a > 7:
        c = 1
    if a > 11:
        c = 2
    if a > 16:
        c = 3
    if a > 20:
        c = 4
    col = mix(tone[c], tone[(c + 1) % 5], 0.35 * rnd(i, j, 19))
    return h, 1 + i + 48 * j, p, col
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=877).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=319)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=441)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=115)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.28, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
