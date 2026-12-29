# Chevron board-formed concrete, 2.4 m across: narrow formwork boards laid in arrow bands, wood grain and open seams printed in pale concrete
grime = 0.35       # rain and dirt
step = 0.5         # steps between the boards
@pixel(units=16, out="id uv e")
def lay(x, y):
    x, y = (x + 2) % 16, (y + 0.5) % 16
    i = floor(x / 4)
    a = x - 4 * i
    s = 1 - 2 * (i % 2)
    v = (y + s * (a - 2)) / 1.0
    j = floor(v)
    return 1 + i + 4 * ((j + 32) % 16), (a / 5.657, (v - j) * 0.7), min(min(v - j, j + 1 - v) * 0.7071, min(a, 4 - a))
w    = lay()
g    = wood_grain(uv=w.uv, id=w.id, ring_scale=6, fiber_scale=50, splinters=0.7, knots=0.4, checks=0.2, seed=1071)
own  = tile_random(w.id, seed=1072).value
seam = w.e.smoothstep(0.05, 0.015)
hh   = 0.55 * step * own + 0.3 * g.height + 0.3 * seam * (fbm(freq=30, octaves=4, seed=1073) - 0.35)
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=1074)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=1075)
wall = mix("#a9a294", "#c2bbac", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
wall = wall * (0.8 + 0.35 * tile_random(w.id, seed=1077).value) * (0.78 + 0.4 * g.grain) * (1 - 0.35 * seam)
age  = weather(hh, amount=grime, run_length=0.15, seed=1078)
wall = mix(wall, wall * mix("#ffffff", "#6f6a60", 0.85), max(age.grime * 0.8, 0.8 * age.runs))
material(relief=0.014, tile_size=2.4, base=surface(albedo=wall, roughness=0.9, height=hh + 0.05 * d.height))
