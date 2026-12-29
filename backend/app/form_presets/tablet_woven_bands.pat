# Tablet woven bands, 12 cm across: cords twined by turning cards, each stitch on the slant, forming chevrons, arrows and diamonds, madder, woad and weld wool
fluff = 0.45       # soft fibres over the threads
pal = ["#a63a2c", "#ecdfc2", "#2f4d74", "#d6a23a", "#2e3b34"]
@pixel(units=54, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 8.5) % 54, (y + 8.5) % 54
    n, u = floor(x / 18), x - 18 * floor(x / 18)
    i = floor(u)
    a = u - i - 0.5
    on = (i > 0 and i < 17)
    e = abs(i - 8.5)
    s = 1 - 2 * (i < 9)
    if n == 1:
        s = 1 - 2 * (i % 2)
    v = y * 32 / 54 + s * a * 0.9
    j = floor(v) % 32
    b = v - floor(v) - 0.5
    k = 0
    if n == 0:
        q = (j + floor(e)) % 8
        k = (q < 2) + 2 * (q > 3 and q < 6)
    elif n == 1:
        q = floor(abs(j % 16 - 7.5)) + floor(e)
        k = 4 - 3 * (q % 6 < 2)
        if q < 3:
            k = 3
    else:
        q = (floor(abs(j % 16 - 7.5)) + 8 - floor(e)) % 8
        k = 2 + (q < 4) - (q == 4)
    if i == 1 or i == 16:
        k = 3 - n
    t = sqrt(max(1 - (a / 0.56) ** 2, 0)) * (0.35 + 0.65 * sqrt(max(1 - (b / 0.54) ** 2, 0)))
    return pal[k], t * on, (1 + i + 20 * n + 60 * j) * on, 0, 0.5 + 0.5 * sin(6.2832 * (v + a)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(270, 30), octaves=3, gain=0.8, seed=320), aniso_noise(scale=(30, 270), octaves=3, gain=0.8, seed=710), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=650)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=203)
r    = tile_random(w.id, seed=258).value
body = w.color * (0.5 + 0.42 * w.height + 0.2 * fib + 0.08 * w.twist + 0.14 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#2a2622", body, w.open)
material(relief=0.008, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
