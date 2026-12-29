# Hexagonal wire netting, 15 cm across: chicken wire, thin galvanised wires twisted together along the upright sides and opening in points
rust = 0.3         # rust on the twists
@pixel(units=5, out="height solid twist id")
def form(x, y):
    best, so, tw, me = 0, 0, 0, 0
    q = 5 / 6
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            cx, cy = i + o, j * q + 0.02 * (rnd((i + 5) % 5, (j + 12) % 12 % 6, 875) - 0.5)
            dx, dy = x - cx, y - cy
            if abs(dy) < 0.21:
                for s in range(2):
                    c = 0.028 * sin(dy * 34 + 3.1416 * s)
                    d = abs(dx - c) / 0.03
                    if d < 1:
                        z = 0.4 + 0.12 * cos(dy * 34 + 3.1416 * s) + 0.22 * sqrt(1 - d * d)
                        if z > best:
                            best, so, tw, me = z, 1, 1, 1 + (i + 5) % 5 + 5 * ((j + 12) % 12 % 6)
            for s in range(2):
                sx = 1 - 2 * s
                d, t = line(dx, dy, 0.015 * sx, 0.2, 0.485 * sx, q - 0.2)
                d = d / 0.028
                if d < 1:
                    z = 0.35 + 0.22 * sqrt(1 - d * d) + 0.1 * sin(3.1416 * t)
                    if z > best:
                        best, so, tw, me = z, 1, 0, 50 + (i + 5) % 5 + 5 * ((j + 12) % 12 % 6) + 60 * s
    return best, so, tw, me
m    = form()
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=882)
soft = fbm(freq=8, octaves=7, gain=0.68, seed=889)
red  = ((soft + 0.12 * m.twist - 0.78 + 0.45 * rust).smoothstep(0, 0.05) * m.solid).threshold(0.5)
material(relief=0.05, tile_size=0.15, base=surface(albedo=mix(mix("#a1a6a8", "#cfd3d4", d.tone), mix("#6d4028", "#9d6540", d.tone), red), metallic=m.solid.threshold(0.5) * (1 - red), roughness=0.36 + 0.16 * d.tone + 0.35 * red, height=m.height, opacity=m.solid))
