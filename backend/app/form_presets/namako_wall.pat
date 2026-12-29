# Namako wall, 1.8 m across: Japanese storehouse wall, square black tiles set on their points with thick rounded ribs of white plaster over every joint
grime = 0.35       # moss and rain marks
puffy = 0.6        # how round the plaster ribs are
@pixel(units=8, out="d id s")
def lay(x, y):
    u, v = (x + y) * 0.5, (x - y) * 0.5 + 8
    i, j = floor(u), floor(v)
    a, b = u - i, v - j
    e = min(min(a, 1 - a), min(b, 1 - b)) * 1.4142
    ii = (i + j) % 8
    return e + 0.012 * fbm(x, y, 0.4, 0.4, 3), 1 + (i % 4) + 4 * ((j + 8) % 4) + 16 * (floor((i + j) / 4) % 2), max(abs(a - 0.5), abs(b - 0.5))
w    = lay()
rib  = (1 - (w.d / 0.17).clamp(0, 1).pow(2)).pow(0.5)
on   = w.d.smoothstep(0.168, 0.155)
own  = tile_random(w.id, seed=1351).value
d    = fine_detail(size=0.025, specks=0.4, pits=0.3, seed=1352)
e    = fine_detail(id=w.id, size=0.04, specks=0.3, pits=0.2, seed=1353)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1354)
tile = mix("#34373c", "#565a60", 0.6 * own + 0.4 * soft) * (0.5 + e.tone)
lime = mix("#d8d4c8", "#ebe7dd", soft) * (0.65 + 0.7 * d.tone)
run  = water_stains(source=on * (1 - on.offset(shift=(0, -0.01))), length=0.08, width=0.015, strength=0.7, seed=1355).out
lime = mix(lime, "#6f705c", grime * soft.smoothstep(0.45, 0.72) * 0.85)
tile = mix(tile, "#a9a89d", 0.5 * grime * run)
wall = mix(tile, lime, on)
material(relief=0.03, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.45 + 0.2 * soft, 0.9, on), height=mix(0.12 + 0.08 * own + 0.04 * e.height, 0.2 + (0.4 + 0.5 * puffy) * rib + 0.04 * d.height, on)))
