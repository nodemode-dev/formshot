# Scrubbing brush, 7 cm across: stiff tufts of tampico fibre set in rows of holes in a beech block, tips splayed and cut level
splayed = 0.5      # how far the tufts spread
wet    = 0.2       # damp wood
@pixel(units=6, out="height id tip")
def brush(x, y):
    best, me, tip = 0, 0, 0
    for m in range(3):
        for n in range(3):
            j = floor(y) + m - 1
            o = 0.25 * (1 - 2 * (j % 2))
            i = floor(x - o) + n - 1
            for g in range(1):
                cx, cy = i + o + 0.5, j + 0.5
                dx, dy = x - cx, y - cy
                r = hypot(dx, dy)
                big = 0.36 + 0.2 * splayed * (0.8 + 0.4 * noise(x, y, 0.35, 0.35, 1261))
                if r < big:
                    p, q = (x + 0.02 * noise(x, y, 0.1, 0.1, 1262)) * 15, y * 15
                    d, who = cells(x, y, 0.062, 1263)
                    lean = 0.62 + 0.3 * who - 0.55 * (r / big) ** 3
                    h = lean * smoothstep(d, 0.0, 0.016) 
                    if h > best:
                        best, me, tip = h, 1 + floor(who * 2000), smoothstep(d, 0.004, 0.02)
    return best, me, tip
k    = brush()
grain = aniso_noise(scale=(6, 180), octaves=5, gain=0.75, seed=1264)
r    = tile_random(k.id, seed=1265).value
fuzz = fbm(freq=170, octaves=4, gain=0.9, seed=1266)
on   = k.height.smoothstep(0.02, 0.1)
fib  = ramp(r, [(0, "#a57f45"), (0.35, "#cfae6d"), (0.7, "#e2ca92"), (1, "#8a6636")]) * (0.2 + 0.9 * k.height) * (0.7 + 0.5 * fuzz)
wood = mix("#a07850", "#c9a478", grain) * (1 - 0.35 * wet) * (0.6 + 0.4 * (1 - on.blur(0.02)))
material(relief=0.05, tile_size=0.07, base=surface(albedo=mix(wood, fib, on), roughness=mix(0.65 - 0.3 * wet, 0.7, on) + 0.1 * fuzz, height=mix(0.05 + 0.02 * grain, 0.12 + 0.88 * k.height, on)))
