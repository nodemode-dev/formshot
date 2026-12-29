# Cellular blanket, 12 cm across: soft open cotton with round cells between crossing threads, hospital and cradle blanket in powder blue
fluff = 0.75       # soft fibres over the threads
pal = ["#a9c0d6", "#c3d5e4"]
@pixel(units=12, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    p, q = x - i - 0.5, y - j - 0.5
    r = hypot(p, q)
    wob = 0.035 * noise(x, y, 0.4, 0.4, 651)
    d = min(0.5 - abs(p), 0.5 - abs(q))
    z = smoothstep(r + wob, 0.27, 0.42)
    s = (x + y * 0.4) * 9
    ss = (y - x * 0.35) * 9
    k = abs(p) > abs(q)
    if k:
        s = ss
    f = s - floor(s) - 0.5
    lump = 0.55 + 0.45 * smoothstep(max(abs(p), abs(q)), 0.3, 0.5) * ((i + j) % 2 * 0.3 + 0.7)
    return pal[k], z * lump * (0.75 + 0.25 * sqrt(max(1 - (f / 0.55) ** 2, 0))), 1 + i + 13 * j + 200 * k, k, 0.5 + 0.5 * cos(6.2832 * f), z > 0.05
w    = cloth()
fib  = mix(aniso_noise(scale=(60, 30), octaves=3, gain=0.8, seed=782), aniso_noise(scale=(30, 60), octaves=3, gain=0.8, seed=768), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=547)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=190)
r    = tile_random(w.id, seed=257).value
body = w.color * (0.45 + 0.35 * w.height + 0.15 * fib + 0.12 * w.twist + 0.08 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#54606c", body, w.open)
material(relief=0.012, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz, opacity=w.open))
