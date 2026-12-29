# Roman road, 3.6 m across: large many-sided basalt blocks worn round by wheels, cart ruts, gravel and grass between them, dark blue-grey
moss = 0.4         # earth and grass in the joints
worn = 0.6         # polish
@pixel(units=7, out="e id rut")
def lay(x, y):
    d, who = cells(x, y, 1.15, 12)
    r = min(abs(x - 1.9 - 0.10 * fbm(y, y, 3, 3, 4)), abs(x - 5.1 - 0.10 * fbm(y, y, 3, 3, 5)))
    return d + 0.035 * fbm(x, y, 0.35, 0.35, 5), 1 + floor(who * 9999), smoothstep(r, 0.34, 0.05)
w    = lay()
own  = tile_random(w.id, seed=1871).value
o2   = tile_random(w.id, seed=1872).value
d    = fine_detail(id=w.id, size=0.05, specks=0.5, pits=0.3, seed=1873)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1874)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1875)
face = w.e.smoothstep(0.035, 0.095)
dome = w.e.smoothstep(0.035, 0.42).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#4f5358"), (0.25, "#62666a"), (0.5, "#454850"), (0.75, "#74716b"), (1, "#595d5f")], size=0.06, seed=1876) * (0.5 + d.tone) * (0.8 + 0.4 * own)
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1877)
bed  = mix(mix("#5f5341", "#8f8168", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = worn * fbm(freq=3, octaves=6, gain=0.6, seed=1878).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
turf = plants(density=(1 - face) * grow, habit="grass", count=420, size=0.04, leaf=0.0025, fullness=0.35, dead=0.4, seed=1879)
on   = turf.height.smoothstep(0.05, 0.12)
wall = mix(wall * (1 - 0.15 * w.rut * face), mix("#5a6a2f", "#b3a45e", turf.dry) * (0.5 + 0.6 * turf.leaf), on)
material(relief=0.035, tile_size=3.6, base=surface(albedo=wall, roughness=rgh - 0.12 * w.rut * face, height=hh - 0.30 * w.rut * face + 0.08 * turf.height))
