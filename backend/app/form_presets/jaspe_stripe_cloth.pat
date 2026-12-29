# Jaspe striped cloth, 30 cm across: bright warp stripes broken by rows of small white tie-dyed dashes, turquoise, orange, purple and green cotton
fluff = 0.25       # soft fibres over the threads
pal = ["#1f8f9a", "#e0702c", "#5b3480", "#3f8c4a", "#ece6d6", "#c3304f"]
st = [0, 5, 1, 2, 1, 3, 0]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    u = i % 64
    s = (u >= 10) + (u >= 22) + (u >= 26) + (u >= 40) + (u >= 44) + (u >= 56)
    k = st[s]
    if (s == 1 or s == 3 or s == 5):
        q = floor((j + 5 * noise(x, y, 0.8, 30, 640 + s)) % 16 / 2 + 0)
        n = floor((u - 10 * (s == 1) - 26 * (s == 3) - 44 * (s == 5)) / 2)
        if s == 1 and (q == n or q == 5 - n) or s == 3 and q == abs(n - 3) + 1 or s == 5 and (q < 2 and n % 3 != 2):
            k = 4
    up = (i + j) % 2
    c, me, tw = b, 128 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 2.0 * (j % 2)) / 4
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=287), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=376), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=608)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=528)
r    = tile_random(w.id, seed=739).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.003, tile_size=0.3, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
