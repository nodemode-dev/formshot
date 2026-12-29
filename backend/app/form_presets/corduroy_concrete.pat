# Corduroy concrete, 1.6 m across: upright ribs hammered off by hand so that broken edges show crushed stone between smooth deep grooves
broken = 0.65      # how much of the ribs is knocked off
grime = 0.4        # soot in the grooves
@pixel(units=16, out="rib id")
def lay(x, y):
    f = x + 0.02 * fbm(x, y, 0.6, 0.6, 5) + 0.5
    i = floor(f)
    a = 0.5 - abs(f - i - 0.5)
    n = fbm(x, y, 0.55, 0.9, 11 + i % 16, 5, 0.62)
    top = smoothstep(a, 0.10, 0.17)
    bite = smoothstep(n + 0.9 * (0.32 - a) + 1.3 * broken - 0.85, 0, 0.12) * top
    return top * (0.95 - bite * (0.28 + 0.3 * scoop(x, y, 0.5, 0.6, 31 + i % 16))), 1 + i % 16
w    = lay()
g    = aggregate(size=0.011, smallest=0.003, amount=0.85, large=0.5, proud=0.6, seed=1001)
brk  = (w.rib.smoothstep(0.25, 0.4) * w.rib.smoothstep(0.93, 0.86))
chip = ramp(tile_random(g.id, seed=1002).value, [(0, "#6b6459"), (0.4, "#a49b8c"), (0.8, "#d0c8b8"), (1, "#94765c")])
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=1003)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=1004)
wall = mix("#a29d92", "#bab4a8", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
wall = mix(wall, mix("#b0a899", chip, 0.8 * g.stone) * (0.55 + 0.8 * d.tone), brk)
hh   = w.rib + 0.10 * g.height * brk
age  = weather(hh, amount=grime, run_length=0.15, seed=1006)
wall = mix(wall, wall * mix("#ffffff", "#6f6a60", 0.85), max(age.grime * 0.8, 0.8 * age.runs))
wall = wall * (0.55 + 0.45 * w.rib.smoothstep(0, 0.3))
material(relief=0.03, tile_size=1.6, base=surface(albedo=wall, roughness=0.93, height=hh + 0.05 * d.height))
