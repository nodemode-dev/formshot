# Toon crazy paving, 1.6 m across: large angular slabs in honey and grey, each tilted its own way, light edges, tufts of grass in the joints
@pixel(units=5, out="d id dx dy")
def cel(x, y):
    near, bx, by, me = 9, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 5, j % 5
            px, py = i + 0.075 + 0.85 * rnd(u, v, 311) - x, j + 0.075 + 0.85 * rnd(u, v, 312) - y
            if hypot(px, py) < near:
                near, bx, by, me = hypot(px, py), px, py, 1 + u + 5 * v
    d = 9
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            px, py = i + 0.075 + 0.85 * rnd(u, v, 311) - x, j + 0.075 + 0.85 * rnd(u, v, 312) - y
            f = hypot(px - bx, py - by)
            if f > 0.0001:
                d = min(d, ((px + bx) * (px - bx) + (py + by) * (py - by)) / (2 * f))
    return d, me, -bx, -by
grass = 0.5        # grass in the joints
tilt = 0.5         # how unevenly the slabs lie
c    = cel()
r, a, b = tile_random(c.id, seed=312).value, tile_random(c.id, seed=313).value, tile_random(c.id, seed=314).value
brush = warp(fbm(freq=8, octaves=3, gain=0.45, seed=315), amount=0.03, freq=6, seed=316)
face = c.d.smoothstep(0.035, 0.06)
lean = ((a - 0.5) * c.dx + (b - 0.5) * c.dy) * tilt
rim  = c.d.smoothstep(0.05, 0.07) * (1 - c.d.smoothstep(0.09, 0.12)) * brush.smoothstep(0.36, 0.46)
tone = (0.5 + 1.6 * lean + 0.6 * (brush - 0.5)).posterize(4)
col  = ramp(r, [(0, "#b59a72"), (0.25, "#9c9890"), (0.5, "#c4a878"), (0.75, "#8f9290"), (0.9, "#a58468")], interpolation="constant") * (0.72 + 0.42 * tone)
crk  = crack_line(count=(5, 5), start=(0.2, 0.3), end=(0.8, 0.6), chance=0.3, width=0.006, wiggle=0.3, branches=1, rough=0, jagged=0.5, seed=316).depth.smoothstep(0.2, 0.5) * face
col  = mix(mix(col, "#efdcb4", rim * 0.75), "#5e4c40", crk * 0.8)
g    = scatter(density=1 - face, count=900, shape="tuft", size=0.034, scale=(0.5, 1), angle=-90, angle_spread=50, seed=317)
gm   = g.height.smoothstep(0.05, 0.12) * (grass * 1.3 - brush * 0.6).clamp(0, 1).smoothstep(0.1, 0.2)
col  = mix(mix("#54452f", col, face), mix("#5e9440", "#9ccb58", g.height), gm)
material(relief=0.04, tile_size=1.6, base=surface(albedo=col, roughness=0.86 - 0.1 * rim, height=mix(0.12 + 0.05 * brush, 0.6 + lean - 0.1 * crk, face) + 0.35 * gm * g.height))
