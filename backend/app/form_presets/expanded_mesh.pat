# Expanded steel mesh, 30 cm across: slit and stretched into diamonds, every strand tilted, galvanised and dusty
strand = 0.17      # width of a strand (0.08 to 0.3)
@pixel(units=8, out="height id tilt")
def mesh(x, y):
    best, me, tl = 0, 0, 0
    v = y * 2
    for k in range(3):
        j = floor(v) + k - 1
        s = 1 - 2 * (abs(j) % 2)
        for m in range(2):
            i = floor(x) + m
            t = x - i + 0.5
            c = j + 0.5 + 0.5 * s * cos(3.14159 * x)
            d = (v - c) / (1 + 0.0 * t)
    c0 = floor(v)
    dmin = 9
    for k in range(4):
        j = floor(v) + k - 1
        s = 1 - 2 * (abs(j) % 2)
        c = j + 0.5 + 0.44 * s * cos(6.2832 * x / 2)
        d = v - c
        if abs(d) < abs(dmin):
            dmin, me = d, 1 + (j + 16) % 16
    h = smoothstep(abs(dmin), strand + 0.05, strand)
    knot = smoothstep(abs(cos(6.2832 * x / 2)), 0.75, 1)
    return h * (0.55 + 0.35 * (dmin / strand) * (1 - knot) + 0.1 * knot), me, dmin
m    = mesh()
on   = m.height.smoothstep(0.02, 0.15)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=2)
dusty = fbm(freq=6, octaves=8, gain=0.68, seed=3).smoothstep(0.52, 0.75)
material(relief=0.03, tile_size=0.3, base=surface(albedo=mix(mix("#9ea3a6", "#c9cdcf", d.tone), "#8c857a", dusty * 0.3), metallic=on.threshold(0.5), roughness=0.44 + 0.14 * d.tone + 0.12 * dusty, height=m.height, opacity=on))
