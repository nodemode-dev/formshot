# Fossil coral rock, 40 cm across: honeycomb of star-shaped cups worn at different depths, sand caught in the deepest
@pixel(units=9, out="wall septa r id")
def corals(x, y):
    d, who = cells(x, y, 0.95, 3)
    d += 0.02 * fbm(x, y, 0.2, 0.2, 5)
    an = noise(x, y, 0.25, 0.25, 4)
    return smoothstep(d, 0.12, 0.05), 0.5 + 0.5 * an, d, 1 + floor(who * 9999)
c    = corals()
r    = tile_random(c.id, seed=2).value
fan  = fbm(freq=60, octaves=4, gain=0.7, mode="ridged", seed=3)
worn = 0.4         # how far the cups are worn flat
deep = c.r.smoothstep(0.05, 0.34)
star = (fan + 0.4 * c.septa).smoothstep(0.75, 1.1) * (1 - c.wall)
h    = 0.85 * c.wall + (1 - c.wall) * (0.62 - (0.55 - 0.4 * worn) * deep * (0.5 + 0.8 * r) + 0.16 * star)
d    = fine_detail(size=0.015, specks=0.4, pits=0.5, seed=4)
rock = palette(colors=[(0, "#cdb798"), (0.5, "#dccbb0"), (0.8, "#b89f7f"), (1, "#e8dcc6")], size=0.12, seed=5) * (0.5 + d.tone)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix("#8f7758", rock, h.smoothstep(0.1, 0.6)), roughness=0.92, height=h + 0.08 * d.height))
