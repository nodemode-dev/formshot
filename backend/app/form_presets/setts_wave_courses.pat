# Setts in waves, 2.2 m across: rows of dark basalt and pale granite setts bent into long rolling waves, promenade paving
moss = 0.3         # moss in the joints
worn = 0.5         # polish by feet and wheels
@pixel(units=22, out="e id pale")
def lay(x, y):
    w1 = 1.5 * sin(6.2831853 * x / 11)
    k = cos(6.2831853 * x / 11) * 0.857
    v = y + w1
    j = floor(v)
    f = v - j
    c = 1 / sqrt(1 + k * k)
    jj = (j + 44) % 22
    u = x * 1.0909091 + 0.5 * (jj % 2) + 0.25 * k * f * 1.2 + 0.1 * noise(x, y, 1, 4, 7)
    i = floor(u)
    a = u - i
    p, q = min(a, 1 - a) * 0.9, min(f, 1 - f) * c
    e = min(p, q) + 0.05 * fbm(x, y, 0.5, 0.5, 9)
    return e, 1 + (i + 48) % 24 + 30 * jj, (jj % 11) < 3
w    = lay()
own  = tile_random(w.id, seed=1811).value
o2   = tile_random(w.id, seed=1812).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1813)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1814)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1815)
face = w.e.smoothstep(0.05, 0.11)
dome = w.e.smoothstep(0.05, 0.3).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#4a4d52"), (0.333, "#5a5d61"), (0.667, "#414449"), (1, "#6a6864")], size=0.06, seed=1816) * (0.5 + d.tone) * (0.8 + 0.4 * own)
rock = mix(rock, mix("#b9b3a6", "#d3cdc0", own) * (0.5 + d.tone), w.pale)
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1817)
bed  = mix(mix("#5e5546", "#8d816b", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = worn * fbm(freq=3, octaves=6, gain=0.6, seed=1818).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
material(relief=0.017, tile_size=2.2, base=surface(albedo=wall, roughness=rgh, height=hh))
