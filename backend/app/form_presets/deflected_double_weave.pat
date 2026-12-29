# Deflected double weave, 16 cm across: two wools that slide aside into round islands and rings, long floats bend round each other, pebble grey and petrol
fluff = 0.55       # soft fibres over the threads
pal = ["#d3cdc1", "#1f5562"]
@pixel(units=64, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 1.5) % 64, (y + 1.5) % 64
    u = x + 1.5 * sin(6.2832 * x / 16) * cos(6.2832 * y / 16)
    v = y + 1.5 * sin(6.2832 * y / 16) * cos(6.2832 * x / 16)
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    p, q = floor(i / 4) % 2, floor(j / 4) % 2
    up = (i + j) % 2
    if p != q:
        up = p
        if (i + j) % 4 == 0 and 0:
            up = 1 - up
    elif floor(i / 8) % 2 == floor(j / 8) % 2:
        up = (floor(i / 2) + floor(j / 2)) % 2
    c, me, tw, col = b, 100 + j % 64, x, pal[q]
    if up > 0.5:
        c, me, tw, col = a, 1 + i % 64, y, pal[p]
    t = sqrt(max(1 - (c / 0.54) ** 2, 0))
    lift = 0.55 + 0.45 * abs(p - q)
    return col, t * lift, me, 1 - up, 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), 1
w    = cloth()
fib  = mix(aniso_noise(scale=(320, 30), octaves=3, gain=0.8, seed=310), aniso_noise(scale=(30, 320), octaves=3, gain=0.8, seed=379), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=58)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=569)
r    = tile_random(w.id, seed=634).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.008, tile_size=0.16, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
