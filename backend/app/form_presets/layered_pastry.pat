# Puff pastry lattice, 20 cm across: glazed strips woven over red jam, flaky layers at every edge
@pixel(units=8, out="height id a jam")
def lattice(x, y):
    p, q = x + y, x - y
    best, me, aa = 0.12, 0, 0
    for k in range(2):
        c = p
        o = q
        if k == 1:
            c, o = q, p
        s = c / 2
        i = floor(s)
        a = (s - i - 0.5) * 2
        if abs(a) < 0.62:
            over = cos(3.14159 * (o / 2 - 0.5 + i + k))
            h = 0.5 + 0.14 * over + 0.26 * sqrt(max(1 - (a / 0.64) ** 2, 0))
            if h > best:
                best, me, aa = h, 1 + (i + 16) % 8 + 8 * k, a
    return best, me, aa, best <= 0.12
l    = lattice()
bake = 0.5         # how brown
soft = fbm(freq=6, octaves=7, gain=0.63, seed=2)
lay  = 0.5 + 0.5 * sin(l.height * 90 + 6 * soft)
edge = abs(l.a).smoothstep(0.4, 0.62)
flake = fbm(freq=30, octaves=5, gain=0.7, seed=3)
crust = ramp(0.45 * soft + 0.3 * l.height + 0.35 * (bake - 0.5) + 0.2 * flake, [(0.15, "#e6bd77"), (0.4, "#d0914a"), (0.65, "#ab6429"), (0.9, "#743a14")])
crust = mix(crust, "#f0d6a0", edge * lay * 0.6)
jam  = mix("#6e0c18", "#b31f2c", soft)
bub  = scatter(count=300, size=0.008, scale=(0.3, 1), softness=1, seed=4)
material(relief=0.055, tile_size=0.2, base=surface(albedo=mix(crust, jam, l.jam), roughness=mix(0.3 + 0.2 * edge + 0.1 * flake, 0.07, l.jam), height=l.height + (0.05 * lay * edge + 0.04 * flake) * (1 - l.jam) + 0.06 * bub.height * l.jam))
