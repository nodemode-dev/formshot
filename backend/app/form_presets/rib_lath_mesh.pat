# Ribbed plaster lath, 30 cm across: galvanised steel lath, herringbone slits between stiff folded ribs, a mesh for plaster to grip
slit = 0.55        # how far the slits are open
@pixel(units=6, out="height solid id")
def form(x, y):
    q = x / 2
    i = floor(q)
    a = (q - i - 0.5) * 2
    rib = abs(abs(a) - 1)
    if rib < 0.15:
        return 0.5 + 0.5 * smoothstep(rib, 0.15, 0.02), 1, 90 + i
    s = 1 - 2 * floor(a + 1)
    t = (y + s * 0.55 * a) * 6 + 0.5 * (floor(abs(a) * 4) % 2)
    k = floor(t)
    f = t - k
    u = abs(a) * 4
    w = abs(u - floor(u) - 0.5) * 2
    hole = min(slit * 0.45 - abs(f - 0.5), 0.85 - w)
    solid = 1 if hole < 0 else 0
    return solid * (0.2 + 0.4 * f), solid, 1 + k % 36 + 40 * (floor(u) + 5 * (s + 1))
m    = form()
r    = tile_random(m.id, seed=397).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=404)
soft = fbm(freq=7, octaves=8, gain=0.68, seed=411)
material(relief=0.04, tile_size=0.3, base=surface(albedo=mix("#979da0", "#cbd0d2", 0.35 * r + 0.35 * d.tone + 0.3 * soft), metallic=m.solid.threshold(0.5), roughness=0.36 + 0.14 * d.tone + 0.1 * soft, height=m.height + 0.01 * d.height, opacity=m.solid))
