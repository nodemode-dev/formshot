# Tram lines in setts, 3.2 m across: grooved steel rails shining between granite setts, tar joints beside the rails, oily dust
moss = 0.3         # moss in the joints
worn = 0.5         # polish by feet and wheels
@pixel(units=24, out="e id steel gro")
def lay(x, y):
    q = min(abs(x - 6.6), abs(x - 17.4))
    s = x - 6.6 if x < 12 else x - 17.4
    s = s if x < 12 else -s
    if q < 0.62:
        g = smoothstep(abs(s - 0.14), 0.17, 0.12)
        return 0.5, 9000 + (x > 12), 1, g
    if q < 0.80:
        return 0.02, 9100, 0, 0
    j = floor(y / 1.0909091)
    f = y / 1.0909091 - j
    lo, wd, n = 0, 0, 0
    if x > 7.4 and x < 16.6:
        lo, wd, n = 7.4, 9.2, 5
    else:
        lo, wd, n = -5.8, 11.6, 6
        x = x - 24 * (x > 12)
    u = (x - lo) / wd * n + 0.5 * (j % 2)
    i = floor(u)
    a = u - i
    m = wd / n
    e = min(min(a, 1 - a) * m, min(f, 1 - f) * 1.09)
    e = min(e, min(x - lo, lo + wd - x))
    return e * 0.8 + 0.04 * fbm(x, y, 0.5, 0.5, 5), 1 + i + 10 * j + 500 * (n == 5), 0, 0
w    = lay()
own  = tile_random(w.id, seed=1891).value
o2   = tile_random(w.id, seed=1892).value
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.3, seed=1893)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1894)
lump = fbm(freq=30, octaves=5, gain=0.6, seed=1895)
face = w.e.smoothstep(0.05, 0.11)
dome = w.e.smoothstep(0.05, 0.3).pow(0.6)
rock = palette(id=w.id, colors=[(0, "#77787a"), (0.25, "#8d8d8c"), (0.5, "#646669"), (0.75, "#9b958c"), (1, "#7d746c")], size=0.06, seed=1896) * (0.5 + d.tone) * (0.8 + 0.4 * own)
grow = (soft - 0.80 + 0.5 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1897)
bed  = mix(mix("#5e5546", "#8d816b", d.tint) * (0.4 + fuzz), mix("#3b4a1c", "#84953f", fuzz), grow)
walk = worn * fbm(freq=3, octaves=6, gain=0.6, seed=1898).smoothstep(0.35, 0.65)
wall = mix(bed, rock * (1 + 0.12 * walk), face)
hh   = mix(0.16 + 0.10 * fuzz * (0.4 + grow), 0.22 + 0.75 * (0.72 * dome + 0.14 * o2 + 0.10 * lump), face) + 0.04 * d.height
rgh  = mix(0.95, 0.84 - 0.42 * walk, face)
br   = aniso_noise(scale=(300, 4), octaves=3, seed=1898)
rusty = fbm(freq=9, octaves=9, gain=0.72, seed=1899)
shine = w.steel * (1 - w.gro) * (rusty - 0.60).smoothstep(0.06, 0)
met  = mix("#6b4a37" * (0.5 + rusty), "#b4b3b0" * (0.8 + 0.4 * br), shine)
met  = mix(met, "#2c2825", w.gro)
wall = mix(wall, met, w.steel)
material(relief=0.014, tile_size=3.2, base=surface(albedo=wall, roughness=mix(rgh, mix(0.85, 0.25 + 0.2 * br, shine), w.steel), height=mix(hh, 0.80 - 0.9 * w.gro, w.steel), metallic=shine.threshold(0.5) * w.steel))
