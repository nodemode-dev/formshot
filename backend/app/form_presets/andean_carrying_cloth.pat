# Andean stripe cloth, 50 cm across: dozens of bright warp stripes of every width with thin bands of little ladders and zigzags, sewn along the middle
fluff = 0.35       # soft fibres over the threads
pal = ["#d02f63", "#7a2150", "#f08a2c", "#f5cf3c", "#2f9a6a", "#2f62ad", "#ece6da", "#28262c"]
ed = [4, 6, 9, 10, 15, 16, 19, 21, 30, 32, 37, 39, 42, 44, 53, 58]
co = [0, 3, 1, 6, 2, 7, 5, 6, 0, 4, 6, 0, 1, 2, 3, 0, 7]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i = floor(x)
    v = y / 2 + 0.5 * (i % 2)
    j = floor(v)
    a, b = x - i - 0.5, v - j - 0.5
    k, on = 0, 1
    u = i
    if u > 63:
        u = 127 - u
    s = 0
    for n in range(16):
        s = s + (u >= ed[n])
    k = co[s]
    if u >= 22 and u < 30:
        k = 7 - (abs((j % 8) - 4) == abs(floor(u - 22) - 4) or abs((j % 8) - 4) + 1 == abs(floor(u - 22) - 4))
    if u >= 46 and u < 52:
        k = 1 + 2 * ((j % 6 < 3) == (u < 49))
    t = sqrt(max(1 - (a / 0.56) ** 2, 0)) * (0.3 + 0.7 * sqrt(max(1 - (b / 0.54) ** 2, 0)))
    g = smoothstep(abs(x - 64), 0, 1.2) * smoothstep(min(x, 128 - x), 0, 1.2)
    return pal[k], t * g * on, (1 + i + 200 * (j % 97)) * on, 0, 0.5 + 0.5 * sin(6.2832 * (y / 2 + a)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=586), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=743), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=434)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=66)
r    = tile_random(w.id, seed=131).value
body = w.color * (0.5 + 0.42 * w.height + 0.2 * fib + 0.08 * w.twist + 0.14 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.006, tile_size=0.5, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
