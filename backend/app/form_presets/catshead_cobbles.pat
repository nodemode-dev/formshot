# Cat-head cobbles, 1.8 m across: big round field stones set on end in earth, village street, humped, shiny, all sizes and colours, grass in between
moss = 0.45        # moss and grass in the joints
wet = 0.35         # damp shine
@pixel(units=12, out="e id")
def lay(x, y):
    best, me = -9, 0
    for k in range(25):
        i, j = floor(x) + k % 5 - 2, floor(y) + floor(k / 5) - 2
        ii, jj = (i + 12) % 12, (j + 12) % 12
        r = 0.40 + 0.34 * rnd(ii, jj, 1) ** 2
        dx, dy = x - i - 0.5 - 0.55 * (rnd(ii, jj, 2) - 0.5), y - j - 0.5 - 0.55 * (rnd(ii, jj, 3) - 0.5)
        t = 3.1416 * rnd(ii, jj, 4)
        a, b = dx * cos(t) + dy * sin(t), -dx * sin(t) + dy * cos(t)
        q = r - hypot(a, b * (1.1 + 0.4 * rnd(ii, jj, 5)))
        if q > best:
            best, me = q, 1 + ii + 12 * jj
    return best + 0.03 * fbm(x, y, 0.5, 0.5, 6), me
w    = lay()
own  = tile_random(w.id, seed=1831).value
o2   = tile_random(w.id, seed=1832).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1833)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1834)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1835)
face = w.e.smoothstep(0.01, 0.07)
dome = w.e.smoothstep(0.01, 0.42).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#77736c"), (0.2, "#94897a"), (0.4, "#5f6165"), (0.6, "#a08a78"), (0.8, "#8a6a5c"), (1, "#a9a294")], size=0.06, seed=1836) * (0.5 + d.tone) * (0.8 + 0.4 * own)
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1837)
bed  = mix(mix("#54483a", "#7f705a", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = wet * fbm(freq=3, octaves=6, gain=0.6, seed=1838).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
turf = plants(density=(1 - face) * grow, habit="grass", count=700, size=0.05, leaf=0.003, fullness=0.3, dead=0.25, seed=1839)
on   = turf.height.smoothstep(0.05, 0.12) * (1 - w.e.smoothstep(0.1, 0.16))
wall = mix(wall, mix("#54672a", "#a3a058", turf.dry) * (0.5 + 0.6 * turf.leaf), on)
material(relief=0.045, tile_size=1.8, base=surface(albedo=wall, roughness=rgh, height=hh + 0.1 * turf.height * on))
