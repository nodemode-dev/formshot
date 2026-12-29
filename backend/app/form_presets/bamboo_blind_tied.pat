# Bamboo blind, 40 cm across: thin split sticks lying side by side, tied with rows of cotton string, light slits between, matchstick shade
gaps = 0.4         # width of the slits
@pixel(units=40, out="height id tie along")
def sticks(x, y):
    w = y + 0.12 * noise(x, y, 14, 3, 911)
    j = floor(w)
    v = j % 40
    b = (w - j - 0.5) / (0.5 - 0.12 * gaps - 0.1 * gaps * rnd(v, 1, 912))
    best, me, ti = 0, 0, 0
    if abs(b) < 1:
        nod = smoothstep(abs((x - 40 * rnd(v, 2, 913) + 60) % 40 - 20), 0.5, 0.0)
        best, me = 0.4 + 0.3 * sqrt(1 - b * b) + 0.12 * nod, 1 + v
    for n in range(2):
        cx = 10 + 20 * n
        s = 1 - 2 * (j % 2)
        d = abs(x - cx - 0.35 * s * cos(3.14159 * (w - j - 0.5))) / 0.24
        e = abs(x - cx + 0.35 * s * cos(3.14159 * (w - j - 0.5))) / 0.24
        if d < 1:
            best, me, ti = 0.72 + 0.28 * sqrt(1 - d * d), 200 + n, 1
        elif e < 1 and best < 0.5:
            best, me, ti = 0.3 + 0.2 * sqrt(1 - e * e), 200 + n, 1
    return best, me, ti, x
k    = sticks()
r    = tile_random(k.id, seed=914).value
s    = tile_random(k.id, seed=915).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=916)
fib  = aniso_noise(scale=(6, 400), octaves=4, gain=0.8, seed=917)
cane = mix(mix("#a9793f", "#d9b375", (0.6 * r + 0.4 * fib).clamp()), "#7d5230", (0.15 - s).smoothstep(0, 0.02) * 0.8) * (0.5 + 0.9 * d.tone) * (0.4 + 0.6 * k.height.smoothstep(0.2, 0.65))
cord = "#e6ddc8" * (0.6 + 0.45 * fbm(freq=200, octaves=3, gain=0.9, seed=918))
gap  = k.id == 0
material(relief=0.008, tile_size=0.4, base=surface(albedo=mix(mix(cane, cord, k.tie), "#2a2119", gap), roughness=0.5 + 0.2 * d.tone + 0.2 * k.tie, height=k.height + 0.02 * fib, opacity=1 - gap))
