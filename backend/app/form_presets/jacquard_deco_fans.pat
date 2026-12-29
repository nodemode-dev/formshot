# Jacquard deco fans, 40 cm across: stacked fans with rays and rims in dull gold and jade on black, cinema curtain cloth
fluff = 0.12       # soft fibres over the threads
pal = ["#2a2a2e", "#cba45a", "#3f7f70"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    best, k = 0, 0
    for q in range(3):
        if best == 0:
            r0 = floor(j / 16) + 2 - q
            o = 16 * (r0 % 2)
            cx = floor((i - o) / 32) * 32 + o + 15.5
            dx, dy = i - cx, r0 * 16 - j - 0.5
            r = hypot(dx, dy)
            if r < 17.4 and dy > 0:
                best = 1
                a = atan2(dy, dx) / 3.14159 * 9
                k = 2 * (floor(a) % 2)
                if r > 15.4 or r > 11.4 and r < 12.6 or r < 3:
                    k = 1
                if r > 12.6 and r < 15.4:
                    k = 0
    f = (k > 0)
    up = (i + j) % 2
    c, me, tw = b, 128 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 3.0 * (j % 2)) / 6
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=575), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=522), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=516)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=76)
r    = tile_random(w.id, seed=242).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0035, tile_size=0.4, base=surface(albedo=body, roughness=0.5 + 0.15 * fib + 0.1 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
