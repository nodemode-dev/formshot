# Waffle slab, 3.6 m across: coffered concrete ceiling, square sunk moulds with sloping sides between a grid of ribs, metro station
grime = 0.3        # stains
leak = 0.3         # water marks round the ribs
@pixel(units=4, out="h1 id e")
def lay(x, y):
    x, y = (x + 0.5) % 4, (y + 0.5) % 4
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    b = box(px, py, 0.40, 0.40, 0.07) + 0.002 * fbm(x, y, 0.2, 0.2, 3)
    s = smoothstep(b, 0.0, -0.13)
    lip = smoothstep(b, 0.02, 0.0) - smoothstep(b, 0.0, -0.012)
    q = min(abs(px), abs(py))
    return 1 - 0.95 * s - 0.03 * smoothstep(0.004 - abs(b + 0.012), 0, 0.004), 1 + i + 4 * j, b
w    = lay()
d    = fine_detail(size=0.025, specks=0.3, pits=0.3, seed=1011)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=1012)
wall = mix("#a5a199", "#bdb8ae", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
hole = scatter(count=420, size=0.0045, scale=(0.2, 1), outline="natural", seed=1014).height.smoothstep(0.1, 0.4)
wall = wall * (0.88 + 0.24 * tile_random(w.id, seed=1015).value * w.e.smoothstep(0, -0.02)) * (0.6 + 0.4 * w.h1)
seam = (0.006 - abs(w.e + 0.012)).smoothstep(0, 0.006)
wall = mix(wall, "#5a554d", max(0.7 * hole, 0.5 * seam))
wet  = (0.05 - abs(w.e)).smoothstep(0, 0.05) * fbm(freq=6, octaves=8, gain=0.7, seed=1016).smoothstep(0.45, 0.65)
wall = mix(wall, "#6b5f4c", leak * wet)
wall = mix(wall, "#77726a", grime * fbm(freq=3, octaves=9, gain=0.66, seed=1017).smoothstep(0.45, 0.8))
material(relief=0.055, tile_size=3.6, base=surface(albedo=wall, roughness=0.88, height=w.h1 - 0.03 * hole + 0.02 * d.height + 0.02 * soft))
