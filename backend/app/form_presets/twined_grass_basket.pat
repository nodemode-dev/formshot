# Twined grass basket, 20 cm across: upright grass stems held by slanting pairs of twined cord in rows, open between, storage basket in straw and rust
loose = 0.5        # how unruly the stems are
@pixel(units=24, out="height id along cord")
def twine(x, y):
    best, me, al, co = 0.0, 0, 0, 0
    w = x + 0.45 * loose * noise(x, y, 2.5, 6, 871)
    i = floor(w)
    a = (w - i - 0.5) / (0.4 + 0.1 * rnd(i % 24, 1, 872))
    if abs(a) < 1:
        best, me, al = 0.18 + 0.3 * sqrt(1 - a * a), 1 + i % 24, y
    j = floor(y / 4)
    b = y - 4 * j - 2
    for s in range(2):
        q = b - 0.72 * (2 * s - 1) * 0.9
        u = x / 2 + 0.5 * s
        n = floor(u)
        f = u - n - 0.5
        d = (q + 1.1 * f * (1 - 2 * s) * 0.9) / 0.52
        e = 1 - (f / 0.62) ** 2 - d * d
        if e > 0:
            z = 0.42 + 0.55 * sqrt(e)
            if z > best:
                best, me, al, co = z, 100 + n % 12 + 12 * j + 100 * s, f * 6 + d * 0.6, 1
    return best, me, al, co
k    = twine()
r    = tile_random(k.id, seed=873).value
fib  = mix(aniso_noise(scale=(256, 8), octaves=4, gain=0.8, seed=874), 0.5 + 0.5 * sin(k.along * 7), 0.6 * k.cord)
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.1, seed=875)
stem = mix("#a8925a", "#dccb92", (0.5 * r + 0.5 * fib).clamp())
cord = mix("#8f4a2a", "#c9824f", (0.4 * r + 0.6 * fib).clamp())
gap  = (k.id == 0)
material(relief=0.02, tile_size=0.2, base=surface(albedo=mix(mix(stem, cord, k.cord) * (0.5 + 0.8 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.1, 0.65)), "#2b2219", gap), roughness=0.75 + 0.15 * d.tone, height=k.height + 0.03 * fib))
