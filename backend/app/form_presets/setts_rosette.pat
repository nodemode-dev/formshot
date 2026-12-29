# Sett rosettes, 2.6 m across: circles of small stones laid ring by ring round a centre stone, corners filled with little cobbles, market square
moss = 0.3         # moss in the joints
worn = 0.5         # polish by feet and wheels
@pixel(units=24, out="e id kind")
def lay(x, y):
    i, j = floor(x / 12), floor(y / 12)
    px, py = x - 12 * i - 6, y - 12 * j - 6
    r = hypot(px, py)
    if r < 5.9:
        k = floor(r + 0.4)
        f = r + 0.4 - k
        if k < 1:
            return 0.4 - r + 0.2, 1 + i + 2 * j, 1
        n = round(6.2831853 * (k + 0.1) / 1.02)
        a = (atan2(py, px) / 6.2831853 + 0.5) * n + 0.5 * (k % 2)
        c = floor(a)
        u = a - c
        e = min(min(u, 1 - u) * 1.02, min(f, 1 - f)) + 0.05 * fbm(x, y, 0.5, 0.5, 5)
        return e, 10 + c % n + 50 * k + 400 * (i + 2 * j), (k == 5) + 0
    d, who = cells(x, y, 0.75, 8)
    return min(d + 0.02 * fbm(x, y, 0.3, 0.3, 9), abs(r - 5.9)) + 0.0, 5000 + floor(who * 4000), 2
w    = lay()
own  = tile_random(w.id, seed=1821).value
o2   = tile_random(w.id, seed=1822).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1823)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1824)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1825)
face = w.e.smoothstep(0.05, 0.11)
dome = w.e.smoothstep(0.05, 0.3).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#8b8983"), (0.333, "#a09c93"), (0.667, "#75746f"), (1, "#aca192")], size=0.06, seed=1826) * (0.5 + d.tone) * (0.8 + 0.4 * own)
rock = mix(rock, mix("#54575b", "#6a6b6c", own) * (0.5 + d.tone), (w.kind == 1).clamp())
rock = mix(rock, mix("#a56e58", "#c39079", own) * (0.5 + d.tone), (w.kind == 2).clamp())
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1827)
bed  = mix(mix("#5e5546", "#8d816b", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = worn * fbm(freq=3, octaves=6, gain=0.6, seed=1828).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
material(relief=0.016, tile_size=2.6, base=surface(albedo=wall, roughness=rgh, height=hh))
