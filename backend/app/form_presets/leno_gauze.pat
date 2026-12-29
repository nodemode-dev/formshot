# Leno gauze, 6 cm across: pairs of warp threads that twist round each other between the wefts and hold them apart, open silk veil in sea green
fluff = 0.3       # soft fibres over the threads
pal = ["#8fb9aa", "#b7d4c6"]
@pixel(units=24, out="color height id side twist open")
def cloth(x, y):
    best, me, side, c, tw = 0, 0, 0, 0, 0
    j = floor(y / 2)
    b = (y / 2 - j - 0.5) * 2
    if abs(b) < 0.3:
        best, me, side, c, tw = 0.62 * sqrt(1 - (b / 0.3) ** 2), 60 + j, 1, b / 0.6, x
    i = floor(x / 2)
    f = 6.2832 * y / 4
    for s in (-1, 1):
        a = (x / 2 - i - 0.5) * 2 - s * 0.3 * sin(f)
        if abs(a) < 0.2:
            t = (0.55 + 0.32 * s * cos(f) * (0.35 + 0.65 * (i % 2 * 2 - 1)) ) * sqrt(1 - (a / 0.2) ** 2)
            if t > best:
                best, me, side, c, tw = t, 1 + i + 30 * (s > 0), 0, a / 0.4, y
    return pal[side], best, me, side, 0.5 + 0.5 * sin(6.2832 * (tw + c)), best > 0
w    = cloth()
fib  = mix(aniso_noise(scale=(120, 30), octaves=3, gain=0.8, seed=506), aniso_noise(scale=(30, 120), octaves=3, gain=0.8, seed=73), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=20)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=674)
r    = tile_random(w.id, seed=317).value
body = w.color * (0.4 + 0.5 * w.height + 0.2 * fib + 0.15 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#25443f", body, w.open)
material(relief=0.007, tile_size=0.06, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz, opacity=w.open))
