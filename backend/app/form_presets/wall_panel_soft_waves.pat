# Wave relief wall panel, 1.6 m across: gypsum panels milled in long soft waves that swell and pinch, white matt lobby wall
relief_depth = 0.6 # how deep the relief is
dust = 0.3         # dust in the hollows
@pixel(units=2, out="h1 id e")
def lay(x, y):
    x, y = (x + 0.37) % 2, (y + 0.31) % 2
    i, j = floor(x), floor(y)
    p = 3.14159265 * x
    a = 0.5 + 0.5 * sin(3.14159265 * (y + 0.55 * sin(p) ) * 1)
    v = y * 9 + 1.1 * sin(p) + 0.8 * sin(2 * p + 3.14159265 * y)
    h = 0.5 + 0.5 * cos(6.2831853 * v)
    return h * (0.35 + 0.65 * a), 1 + i + 2 * j, min(min(x - i, i + 1 - x), min(y - j, j + 1 - y))
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=1031)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=1032)
own  = tile_random(w.id, seed=1033).value
seam = w.e.smoothstep(0.012, 0.004)
wall = mix("#d2cdc2", "#e6e1d7", 0.5 * soft + 0.5 * w.h1) * (0.7 + 0.6 * d.tone) * (0.94 + 0.12 * own)
low  = 1 - cavity(w.h1, radius=0.02, strength=5)
wall = mix(wall, "#a59e90", (dust * (0.6 * low + 0.7 * soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
wall = mix(wall, "#4c4841", 0.75 * seam)
material(relief=0.03, tile_size=1.6, base=surface(albedo=wall, roughness=0.7, height=(0.25 + 0.75 * relief_depth) * w.h1 - 0.12 * seam + 0.02 * d.height))
