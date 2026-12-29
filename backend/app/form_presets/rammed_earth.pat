# Rammed earth wall, 2 m across: lifts of ochre, red and grey soil, pebbles pressed in, a crumbling line between every lift
lifts = 9          # number of layers (4 to 16)
@pixel(units=1, out="id up")
def lift(x, y):
    v = y * lifts + 0.22 * fbm(x, y, 0.4, 0.1, 3)
    j = floor(v)
    return 1 + (j + lifts) % lifts, v - j
l    = lift()
r    = tile_random(l.id, seed=2).value
d    = fine_detail(size=0.02, specks=0.6, pits=0.45, seed=3)
soil = ramp(r, [(0, "#a8744a"), (0.25, "#c49a6a"), (0.45, "#8f5438"), (0.65, "#a89a84"), (0.85, "#d2b388")], interpolation="constant")
var  = fbm(freq=8, octaves=8, gain=0.7, seed=4)
seam = max((l.up - 0.9).smoothstep(0, 0.1), (0.05 - l.up).smoothstep(0, 0.05)) * fbm(freq=14, octaves=6, gain=0.7, seed=5).smoothstep(0.35, 0.65)
peb  = scatter(density=0.3 + 0.7 * (1 - l.up), count=420, size=0.011, scale=(0.3, 1), rough=0.6, softness=1, seed=6)
pr   = tile_random(peb.id, seed=7).value
on   = peb.height.smoothstep(0.2, 0.45)
col  = soil * (0.62 + 0.4 * var + 0.4 * (d.tone - 0.5)) * (0.85 + 0.25 * l.up)
col  = mix(col, mix("#6f6a62", "#c2b8a6", pr), on)
material(relief=0.01, tile_size=2.0, base=surface(albedo=col * (1 - 0.35 * seam), roughness=0.93 - 0.2 * on, height=0.5 + 0.14 * l.up + 0.16 * d.height - 0.35 * seam + 0.2 * peb.height))
