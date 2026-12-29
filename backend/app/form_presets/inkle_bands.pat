# Inkle bands, 15 cm across: four narrow woven ribbons side by side, ladders, dashes, checks and rails in strong cotton colours, dark gaps between
fluff = 0.2       # soft fibres over the threads
pal = ["#1f6f78", "#f0e8d6", "#d2542f", "#e9b23c", "#2c2b33", "#7a2f58"]
@pixel(units=72, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 8.5) % 72, (y + 8.5) % 72
    i = floor(x)
    v = y / 2 + 0.5 * (i % 2)
    j = floor(v)
    a, b = x - i - 0.5, v - j - 0.5
    k, on = 0, 1
    n, u = floor(i / 18), i % 18
    on = (u > 0 and u < 17)
    e = min(u - 1, 16 - u)
    if n == 0:
        k = 2 * (e < 2) + 3 * (e == 2)
        if e > 2:
            k = (j % 4 < 2)
    elif n == 1:
        k = 4 * (e < 1) + 3 * (e == 1) + 5 * (e > 1)
        if e > 3 and (i + floor(j / 3)) % 2 == 0:
            k = 1
    elif n == 2:
        k = 1 * (e < 2) + 0
        if e >= 2:
            k = 4 * ((floor((e - 2) / 2) + floor(j / 2)) % 2) + 1 * ((floor((e - 2) / 2) + floor(j / 2)) % 2 == 0)
        if e == 2:
            k = 2
    else:
        k = 3 * (e < 3) + 2 * (e == 3 or e == 0)
        if e > 3:
            k = 5
            if (j + 2 * (i % 2)) % 8 < 3:
                k = 1
    t = sqrt(max(1 - (a / 0.56) ** 2, 0)) * (0.3 + 0.7 * sqrt(max(1 - (b / 0.54) ** 2, 0)))
    g = 0.45 + 0.55 * smoothstep(min(u, 17 - u) + 0.5, 0, 4)
    return pal[k], t * g * on, (1 + i + 200 * (j % 97)) * on, 0, 0.5 + 0.5 * sin(6.2832 * (y / 2 + a)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(360, 30), octaves=3, gain=0.8, seed=662), aniso_noise(scale=(30, 360), octaves=3, gain=0.8, seed=643), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=421)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=175)
r    = tile_random(w.id, seed=695).value
body = w.color * (0.5 + 0.42 * w.height + 0.2 * fib + 0.08 * w.twist + 0.14 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#2a2622", body, w.open)
material(relief=0.008, tile_size=0.15, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
