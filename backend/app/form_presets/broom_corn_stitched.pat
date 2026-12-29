# Corn broom, 24 cm across: stiff straw bristles pressed flat and sewn through with rows of red twine, kitchen broom close up
frayed = 0.5       # broken straws
@pixel(units=60, out="height id thread")
def straws(x, y):
    best, me, th = 0.05, 0, 0
    for n in range(4):
        i = floor(x) + n - 1
        u = i % 60
        c = i + 0.5 + 1.6 * frayed * noise(i * 1.0, y, 3, 22, 991) + 0.7 * (rnd(u, 1, 992) - 0.5)
        w = 0.4 + 0.45 * rnd(u, 2, 993)
        d = (x - c) / w
        if abs(d) < 1:
            z = 0.15 + 0.35 * sqrt(1 - d * d) + 0.35 * rnd(u, 3 + floor((y / 60 + rnd(u, 4, 994)) % 1 * 2), 995)
            if z > best:
                best, me = z, 1 + u + 60 * floor((y / 60 + rnd(u, 4, 994)) % 1 * 2)
    for n in range(3):
        j = 20 * n + 10
        b = y - j
        press = exp(0 - (b / 2.4) ** 2)
        best = best * (1 - 0.55 * press)
        t = (x / 5 + 0.5 * n) % 1
        e = abs(b - 0.5 * (t - 0.5)) / 0.62
        if e < 1 and t < 0.8:
            best, me, th = 0.35 + 0.4 * sqrt(1 - e * e) * sqrt(max(sin(3.9 * t), 0)), 900 + n, 1
    return best, me, th
k    = straws()
r    = tile_random(k.id, seed=996).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=998)
fib  = aniso_noise(scale=(400, 5), octaves=4, gain=0.8, seed=999)
corn = ramp((0.65 * r + 0.4 * fib - 0.05).clamp(), [(0, "#94783f"), (0.4, "#c2a159"), (0.8, "#ddc27e"), (1, "#a9a35c")]) * (0.5 + 0.8 * d.tone) * (0.25 + 0.85 * k.height.smoothstep(0.05, 0.75))
red  = "#b03a34" * (0.6 + 0.6 * fbm(freq=200, octaves=3, gain=0.9, seed=1000))
material(relief=0.016, tile_size=0.24, base=surface(albedo=mix(corn, red, k.thread), roughness=0.6 + 0.2 * d.tone + 0.15 * k.thread, height=k.height + 0.03 * fib))
