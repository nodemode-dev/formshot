# Rib basket, 34 cm across: melon basket, thick bowed ribs swelling under thin white oak weavers, diamond wrapped eye in the middle
swell = 0.6        # how far the ribs push out
@pixel(units=16, out="height id along")
def ribs(x, y):
    dx, dy = x - 8, y - 8
    e = abs(dx) + abs(dy)
    if e < 4.6:
        s = 1 if dx * dy > 0 else -1
        n = floor(e * 1.9)
        f = e * 1.9 - n - 0.5
        z = 0.75 + 0.25 * sqrt(max(1 - (f / 0.5) ** 2, 0)) + 0.35 * smoothstep(min(abs(dx), abs(dy)), 0.6, 0) - 0.03 * e
        return z, 900 + n + 20 * (dx > 0) + 40 * (dy > 0), dx - s * dy
    t = x + 0.75 * sin(6.2832 * x / 16) * sin(3.14159 * y / 16)
    c = t / 2
    i = floor(c)
    a = c - i - 0.5
    j = floor(y * 2.5)
    b = y * 2.5 - j - 0.5
    front = 0.5 + 0.5 * cos(6.2832 * (c / 2 + 0.5 * (j % 2)) + 0.0)
    bump = sqrt(max(1 - (a / 0.4) ** 2, 0))
    wv = sqrt(max(1 - (b / 0.53) ** 2, 0))
    z = 0.12 + 0.2 * wv + 0.42 * front * (0.4 + swell * bump)
    q = 0.2 + 0.35 * bump
    if q > z and abs(a) < 0.4:
        return q, 700 + i % 8, y
    return z, 1 + j % 40, x
k    = ribs()
r    = tile_random(k.id, seed=901).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=903)
fib  = aniso_noise(scale=(10, 256), octaves=4, gain=0.8, seed=904)
oak  = mix("#a88353", "#dfc391", (0.55 * r + 0.45 * fib).clamp()) * (0.5 + 0.9 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.08, 0.75))
material(relief=0.034, tile_size=0.34, base=surface(albedo=oak, roughness=0.6 + 0.2 * d.tone, height=k.height + 0.02 * fib))
