# Safety belt webbing, 16 cm across: glossy black straps with five woven chevron ribs, laid edge to edge, thin steel-grey border yarns
fluff = 0.05       # soft fibres over the threads
pal = ["#2b2b2f", "#3a3a40", "#8b8f96"]
@pixel(units=64, out="color height id side twist open")
def cloth(x, y):
    n = floor(x / 32)
    u = x - 32 * n
    e = min(u, 32 - u)
    i = floor(u)
    r = floor(abs(u - 16) / 3.2)
    s = 1 - 2 * ((r + (u > 16)) % 2)
    q = (y + s * u) / 4
    k = floor(q)
    g = q - k - 0.5
    f = u - i - 0.5
    rib = abs(u - 16) / 3.2 - r - 0.5
    t = sqrt(max(1 - (g / 0.54) ** 2, 0)) * (0.7 + 0.3 * sqrt(max(1 - (f / 0.56) ** 2, 0)))
    col = pal[(k + r) % 2]
    if e < 2 and e > 1:
        col = pal[2]
    on = (e > 0.35)
    z = (0.45 * t + 0.35 * sqrt(max(1 - (rib / 0.55) ** 2, 0)) + 0.2) * smoothstep(e, 0, 2.5)
    return col, z * on, (1 + i + 40 * n) * on, 0, 0.5 + 0.5 * sin(6.2832 * (q + f)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(320, 30), octaves=3, gain=0.8, seed=441), aniso_noise(scale=(30, 320), octaves=3, gain=0.8, seed=395), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=280)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=47)
r    = tile_random(w.id, seed=239).value
body = w.color * (0.6 + 0.4 * w.height + 0.25 * fib + 0.1 * w.twist + 0.08 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#1e1e20", body, w.open)
material(relief=0.0045, tile_size=0.16, base=surface(albedo=body, roughness=0.34 + 0.2 * fib + 0.1 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
