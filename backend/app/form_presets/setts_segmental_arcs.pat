# Setts in segmental arches, 2.4 m across: small granite cubes in side by side arches that climb the street, each row a flat curve, grey and rosy stones
moss = 0.3         # moss in the joints
worn = 0.5         # polish by feet and wheels
@pixel(units=24, out="e id")
def lay(x, y):
    i = floor(x / 6)
    a = x - 6 * i - 3
    s = a / 4.2426407
    arc = (sqrt(1 - s * s) - 0.7071) * 4.2426407
    v = y + arc
    j = floor(v)
    t = asin(s) / 0.7853982
    n = 7
    u = (t * 0.5 + 0.5) * (n - (j % 2)) + 0.12 * noise(x, y, 1, 3, 3)
    k = clamp(floor(u), 0, n - (j % 2) - 1)
    u = u - k
    v = v - j
    p, q = min(u, 1 - u) * 0.92, min(v, 1 - v)
    e = min(p, q) - 0.4 * max(0.16 - max(p, q), 0) + 0.05 * fbm(x, y, 0.5, 0.5, 5)
    return e, 1 + k + 10 * i + 50 * (j % 24)
w    = lay()
own  = tile_random(w.id, seed=1801).value
o2   = tile_random(w.id, seed=1802).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1803)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1804)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1805)
face = w.e.smoothstep(0.05, 0.11)
dome = w.e.smoothstep(0.05, 0.3).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#7d7c7b"), (0.333, "#95908a"), (0.667, "#a58478"), (1, "#6b6c6e")], size=0.06, seed=1806) * (0.5 + d.tone) * (0.8 + 0.4 * own)
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1807)
bed  = mix(mix("#5e5546", "#8d816b", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = worn * fbm(freq=3, octaves=6, gain=0.6, seed=1808).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
material(relief=0.017, tile_size=2.4, base=surface(albedo=wall, roughness=rgh, height=hh))
