# Dotted net, 7 cm across: clear hexagon mesh with small round darned spots in staggered rows, dusty pink veil
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@helper
def hexd(x, y):
    # distance to the wall of a hexagon net, one mesh wide = 1, tall step 0.875
    u, v = x, y / 0.875
    best, two = 9, 9
    for k in range(-1, 2):
        j = floor(v) + k
        off = 0.5 * (j % 2)
        i = floor(x - off)
        for m in range(2):
            d = hypot(x - i - m - off, (v - j) * 0.866)
            if d < best:
                best, two = d, best
            elif d < two:
                two = d
    return (two - best) * 0.5
@pixel(units=28, out="height side id twist")
def lace_(x, y):
    t = 0.45 * cord(hexd(x, y), 0.1)
    n = floor(y / 7)
    px = x - 7 * floor(x / 7 - 0.5 * (n % 2)) - 3.5 - 3.5 * (n % 2)
    py = y - 7 * n - 3.5
    r = hypot(px, py)
    me = 1
    if r < 1.45 + 0.1 * cos(7 * atan2(py, px)):
        f = (px + 0.4 * py) * 2.2
        f = f - floor(f) - 0.5
        t = 0.6 + 0.4 * cord(f, 0.55) * sqrt(max(1 - (r / 1.6) ** 2, 0))
        me = 2 + floor(x / 7 - 0.5 * (n % 2)) % 4 + 5 * n
    return t, 0, me, 0.5 + 0.5 * sin(6.2832 * (x + y))
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=817)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=465), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=840), w.side)
r    = tile_random(w.id, seed=118).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#b97a7c", "#f0d3d0", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#5a4447"
body = mix(under, yarn, on)

material(relief=0.004, tile_size=0.07, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
