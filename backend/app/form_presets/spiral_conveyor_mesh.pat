# Spiral conveyor mesh, 15 cm across: flattened steel spirals leaning left and right, hinged on cross rods, the belt of an oven
scorch = 0.4       # brown from the oven
@pixel(units=6, out="height id solid")
def form(x, y):
    z, me, so = 0, 0, 0
    i = floor(x)
    s = 1 - 2 * (i % 2)
    a = x - i - 0.5
    for k in range(2):
        ii = i if k == 0 else i + (1 if a > 0 else -1)
        ss = 1 - 2 * (abs(ii) % 2)
        aa = x - ii - 0.5
        t = (y * 2.5 + ss * aa * 0.62)
        n = floor(t)
        f = (t - n - 0.5) / 0.24
        if abs(f) < 1 and abs(aa) < 0.62:
            w = 0.35 + 0.42 * cos(aa / 0.62 * 1.5708) ** 0.6 + 0.2 * sqrt(1 - f * f)
            if w > z:
                z, me, so = w, 1 + n % 15 + 15 * ((ii + 6) % 6), 1
    r = (x - round(x)) / 0.075
    if abs(r) < 1:
        w = 0.42 + 0.14 * sqrt(1 - r * r)
        if w > z:
            z, me, so = w, 200 + round(x) % 6, 1
    return z, me, so
m    = form()
r    = tile_random(m.id, seed=163).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=170)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=177)
hot  = (soft + 0.15 * r - 0.62 + 0.4 * scorch).smoothstep(0, 0.3)
material(relief=0.07, tile_size=0.15, base=surface(albedo=mix(mix("#9b9fa1", "#cfd2d3", 0.5 * d.tone + 0.5 * r), "#a07a58", hot * 0.75), metallic=m.solid.threshold(0.5), roughness=0.28 + 0.14 * d.tone + 0.2 * hot, height=m.height, opacity=m.solid))
