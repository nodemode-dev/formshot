# Rod and cable weave, 10 cm across: architectural metal fabric, straight rods held by bundles of four fine cables that pass over and under
polish = 0.5       # polish of the rods
@pixel(units=6, out="height id solid lay")
def form(x, y):
    j = floor(y)
    b = (y - j - 0.5) / 0.26
    z, me, so, la = 0, 0, 0, 0
    if abs(b) < 1:
        z, me, so = 0.35 + 0.35 * sqrt(1 - b * b), 1 + j, 1
    q = x / 1.5
    i = floor(q)
    a = (q - i - 0.5) * 1.5 / 0.1
    k = floor(a + 2)
    if k >= 0 and k < 4:
        u = (a + 2 - k - 0.5) * 2
        s = 1 - 2 * ((k + i) % 2)
        tw = 0.03 * abs(2 * fract((y * 5 + u * 0.35)) - 1)
        w = 0.42 + 0.38 * s * cos(3.1416 * (y - 0.5)) + 0.14 * sqrt(max(1 - u * u, 0)) + tw
        if w > z:
            z, me, so, la = w, 20 + k + 4 * i, 1, 1
    return z, me, so, la
m    = form()
r    = tile_random(m.id, seed=54).value
draw = aniso_noise(scale=(6, 300), octaves=3, gain=0.8, seed=61)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=68)
material(relief=0.07, tile_size=0.1, base=surface(albedo=mix("#a3a6a8", "#dfe1e2", 0.4 * draw * (1 - m.lay) + 0.3 * r + 0.3 * soft), metallic=m.solid.threshold(0.5), roughness=0.36 - 0.26 * polish * (1 - m.lay) + 0.12 * draw + 0.06 * soft, height=m.height, opacity=m.solid))
