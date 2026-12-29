# Upholstery webbing, 40 cm across: wide jute straps with black lines and a herringbone face, plaited over and under below a chair seat
fluff = 0.4       # soft fibres over the threads
pal = ["#b8935c", "#a07c49", "#33291f", "#8f2f28"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x / 32), floor(y / 32)
    a, b = x - 32 * i - 16, y - 32 * j - 16
    over = (i + j) % 2
    c, l, side, v = a, b, 0, y
    if (over == 1 or abs(a) > 14) and abs(b) <= 14:
        c, l, side, v = b, a, 1, x
    n = floor(c + 32)
    m = n % 8
    if m > 3:
        m = 7 - m
    q = (v + m) / 4
    k = floor(q)
    f, g = c - floor(c) - 0.5, q - k - 0.5
    t = sqrt(max(1 - (f / 0.56) ** 2, 0)) * sqrt(max(1 - (g / 0.56) ** 2, 0))
    col = pal[(k + floor(n / 4)) % 2]
    if abs(abs(c) - 9.5) < 1:
        col = pal[2]
    if abs(c) < 1:
        col = pal[3]
    on = (abs(c) <= 14)
    z = 0.25 * t + 0.75 * (0.55 + 0.42 * cos(3.1416 * l / 32)) * smoothstep(14.4 - abs(c), 0, 1.5)
    return col, z * on, (1 + n + 70 * (i + 4 * j) + 1200 * side) * on, side, 0.5 + 0.5 * sin(6.2832 * (q + f)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=392), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=389), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=390)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=721)
r    = tile_random(w.id, seed=543).value
body = w.color * (0.4 + 0.42 * w.height + 0.3 * fib + 0.08 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#2a241e", body, w.open)
material(relief=0.016, tile_size=0.4, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
