# Cob wall, 1.4 m across: earth and straw trodden together and piled by the fork in soft lifts, bulging, stubbly with straw ends
straw = 0.6        # how much straw shows
rain = 0.4         # washed by rain
f1   = fbm(freq=3, octaves=4, gain=0.5, seed=801)
@pixel(units=6, out="v id")
def lift(x, y):
    q = y + 0.35 * fbm(x, y, 2.5, 1.6, 7, 4)
    j = floor(q)
    return q - j, 1 + (j + 6) % 6
l    = lift()
d    = fine_detail(size=0.03, specks=0.6, pits=0.5, cracks=0.2, seed=802)
clod = worley(scale=13, bend=0.6, jitter=1, seed=803)
lump = 1 - clod.f1.clamp()
hay  = scatter(count=3200, shape="line", size=0.026, aspect=0.028, scale=(0.3, 1), angle_spread=360, seed=804)
hs   = hay.height * (0.25 + 0.75 * fbm(freq=6, octaves=4, seed=805).smoothstep(0.35, 0.6))
hn   = (hs - 0.75 + 0.6 * straw).smoothstep(0, 0.1)
peb  = scatter(count=260, shape="pebble", size=0.012, scale=(0.3, 1), seed=806)
pn   = peb.height.smoothstep(0.2, 0.4)
soil = palette(colors=["#9b6f48", "#ad8259", "#8a6242", "#b99470"], size=0.3, seed=807) * (0.45 + 1.1 * d.tone) * (0.8 + 0.3 * tile_random(l.id, seed=808).value)
seam = (0.12 - l.v).smoothstep(0, 0.1)
wash = aniso_noise(scale=(60, 4), octaves=4, seed=809).smoothstep(0.5, 0.8) * rain
wall = mix(soil * (1 - 0.45 * seam), "#d6bd86" * (0.6 + 0.6 * hay.height), hn * 0.85)
wall = mix(wall, mix("#7b7468", "#b5ab98", tile_random(peb.id, seed=810).value), pn)
wall = wall * (1 + 0.25 * wash)
material(relief=0.06, tile_size=1.4, base=surface(albedo=wall, roughness=0.95, height=0.35 * f1 + 0.3 * l.v.smoothstep(0, 0.4) + 0.22 * lump - 0.05 * wash + 0.07 * d.height + 0.05 * hn + 0.08 * pn))
