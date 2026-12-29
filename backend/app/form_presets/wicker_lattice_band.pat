# Rattan furniture lattice, 50 cm across: round rattan canes crossing in open diamonds between bands of tight weaving, conservatory chair in honey brown
lacquer = 0.5      # gloss of the varnish
@pixel(units=8, out="height id")
def chair(x, y):
    best, me = 0, 0
    b = y % 4
    if b < 1.5:
        v = b * 6
        j = floor(v)
        f = v - j - 0.5
        ph = 0.5 + 0.5 * cos(6.2832 * (x + 0.5 * (j % 2)))
        z = 0.12 + 0.22 * sqrt(max(1 - (f / 0.52) ** 2, 0)) + 0.42 * ph
        a = abs(x - floor(x + 0.5)) / 0.14
        best, me = z * smoothstep(f, -0.52, -0.4), 1 + j + 9 * floor(y / 4)
        if a < 1 and 0.36 + 0.22 * sqrt(1 - a * a) > z:
            best, me = 0.36 + 0.22 * sqrt(1 - a * a), 50 + round(x) % 8
        return best, me
    t = (b - 1.5) / 2.5
    for s in (-1, 1):
        for n in range(2):
            u = x + s * t * 2 + n * 0.5 + 0.25
            i = floor(u + 0.5)
            d = abs(u - i) / 1.28 / 0.11
            if d < 1 and n < 1 or d < 1:
                k = floor((x - s * t * 2) + 0.5)
                z = 0.42 + 0.3 * sqrt(1 - d * d) + 0.12 * s * cos(3.14159 * (i + 0.0)) * cos(6.2832 * t)
                if z > best:
                    best, me = z, 100 + i % 8 + 10 * n + 40 * (s + 1) + 200 * floor(y / 4)
    e = min(b - 1.5, 4 - b) / 0.2
    if e < 1:
        g = x * 3 + 1.2 * e
        z = 0.55 + 0.4 * sqrt(1 - e * e) * (0.7 + 0.3 * abs(sin(3.14159 * g)))
        if z > best:
            best, me = z, 600 + floor(g) % 24 + 30 * (b > 3) + 60 * floor(y / 4)
    return best, me
k    = chair()
r    = tile_random(k.id, seed=931).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.15, seed=932)
hole = k.height.smoothstep(0.1, 0.02)
cane = mix("#8f5f33", "#c9985c", (0.6 * r + 0.5 * d.tint).clamp()) * (0.5 + 0.8 * d.tone) * (0.4 + 0.6 * k.height.smoothstep(0.1, 0.7))
material(relief=0.032, tile_size=0.5, base=surface(albedo=mix(cane, "#241c15", hole), roughness=mix(0.55 - 0.35 * lacquer + 0.15 * d.tone, 0.9, hole), height=k.height + 0.02 * d.height, opacity=1 - hole))
