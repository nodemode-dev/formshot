# 3D print infill, tri-hexagon, 7 cm across: crossing lines of orange filament making stars, hexagons and triangles, small strings and blobs
stringing = 0.4    # hairs of plastic between the walls
depth = 0.5        # depth of the relief
@pixel(units=6, out="h_ lay cross")
def star(x, y):
    x = x * 7 / 6
    best, l, c = 0, 0, 0
    yy = y * 8 / 6 + 0.3
    n = 0
    for k in range(3):
        if k == 0:
            v = yy
        elif k == 1:
            v = x + 0.5 * yy
        else:
            v = x - 0.5 * yy
        f = abs(v - floor(v) - 0.5)
        if k > 0:
            f = f * 0.894
        else:
            f = f * 0.857
        w = 0.085
        if f < w:
            n += 1
            h = 0.52 + 0.08 * k + 0.24 * sqrt(1 - (f / w) ** 2)
            if h > best:
                best, l = h, k
    return best + 0.06 * (n > 1), l, n > 1
p    = star()
hair = scratches(count=int(150 * stringing), length=(0.04, 0.14), width=0.0016, angle_spread=180, curve=0.4, profile="round", seed=195)
blob = scatter(count=60, size=0.011, scale=(0.3, 1), softness=1, seed=202)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=211)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=219)
on   = p.h_.smoothstep(0.1, 0.3)
bed  = waves(shape="sine", freq=(60, -60))
col  = mix("#d85a12", "#f59a3c", 0.7 * p.h_ + 0.25 * soft)
material(relief=0.035, tile_size=0.07, base=surface(albedo=mix(mix("#7a3410", "#94441a", bed), mix(col, "#f7b978", hair * (1 - on)), max(on, hair)),
    roughness=0.28 + 0.14 * fine, height=(max(p.h_ + 0.2 * blob.height * on, 0.3 * hair) + 0.02 * bed * (1 - on)) * (0.4 + 1.2 * depth)))
