# Folded jaspilite, 60 cm across: scarlet jasper and silver iron layers crumpled into sharp zigzag folds

tight = 0.6        # how high the folds stand
@pixel(units=6, out="t s")
def zig(x, y, k):
    w = x + 0.35 * fbm(x, y, 3, 3, 211, 3) + 0.33333 * y
    a = w * 1.0 - floor(w)
    v = abs(a - 0.5) * 2
    w2 = 2 * (x + 0.2 * fbm(x, y, 1.5, 1.5, 212, 3))
    v2 = abs(w2 - floor(w2) - 0.5) * 2
    t = y - 1.4 * k * v * (0.8 + 0.5 * noise(x, y, 3, 3, 213)) - 0.35 * k * v2 + 0.06 * fbm(x, y, 0.5, 0.5, 214, 3)
    return t, v
z = zig(k=tight)
@pixel(units=6, out="kind fine")
def beds(x, y, t):
    q = 7 * t
    s = q + 0.4 * sin(6.2832 * q / 3)
    return rnd((floor(s) + 420) % 42, 0, 215), 0.5 + 0.5 * noise(x, t, 2, 0.04, 216)
b = beds(z.t)
d = fine_detail(size=0.018, specks=0.4, pits=0.06, seed=217)
iron = (b.kind < 0.42) * 1.0
red = ramp(b.kind, [(0, "#b2382a"), (0.6, "#c8513a"), (0.75, "#8a2420"), (0.9, "#dba08a")], interpolation="constant")
stone = mix(red, mix("#5f6167", "#b4b6ba", b.fine), iron) * (0.55 + 0.35 * b.fine + 0.55 * d.tone)
material(relief=0.0015, tile_size=0.6, base=surface(albedo=stone, metallic=iron, roughness=mix(0.13 + 0.1 * d.tone, 0.26 + 0.12 * b.fine, iron), height=0.5 + 0.1 * d.height + 0.06 * iron))
