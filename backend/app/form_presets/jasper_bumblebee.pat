# Bumblebee stone, 10 cm across: sulphur yellow, orange and soot black layers from a volcano, bulging round pockets like the coat of a bee

soot = 0.5         # share of black
@pixel(units=6, out="t pocket")
def bee(x, y):
    t, pk = y + 0.35 * noise(x, y, 3, 3, 2241) + 0.03 * fbm(x, y, 0.4, 0.4, 2242, 3), 0
    i0, j0 = floor(x / 2), floor(y / 2)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 6) % 3, (j + 6) % 3
            px, py = x - 2 * (i + rnd(u, v, 2243)), y - 2 * (j + rnd(u, v, 2244))
            r0 = 0.25 + 0.45 * rnd(u, v, 2245)
            r = hypot(px, py)
            t -= sign(py) * r0 * 0.9 * exp(-(r / (1.5 * r0)) ** 2) * min(1, abs(py) * 8)
            pk = max(pk, 1 - r / r0)
    return t, pk
b = bee()
@pixel(units=6, out="kind thin")
def coat(x, y, t):
    q = t * 5 + 0.5 * sin(6.2832 * t / 3)
    return 0.75 * rnd((floor(q) + 300) % 30, 0, 2246) + 0.25 * (0.5 + 0.5 * noise(0.5, t, 6, 0.05, 2247)), 0.5 + 0.5 * noise(x, t, 2, 0.03, 2248)
c = coat(b.t)
d = fine_detail(size=0.02, specks=0.5, pits=0.12, seed=2249)
lay = ramp(c.kind, [(0.08, "#232021"), (0.3, "#4a4238"), (0.36, "#c96a1c"), (0.5, "#e8a51f"), (0.68, "#f0d23f"), (0.85, "#e8dfae")])
stone = mix(mix("#edbb2a", "#f0dc66", c.thin), lay, 0.45 + soot)
heart = b.pocket.smoothstep(0.35, 0.5)
stone = mix(stone, mix("#e07f1f", "#efc64a", d.tint), heart) * (0.72 + 0.56 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.2 + 0.12 * d.tone, height=0.5 + 0.1 * d.height))
