# Migmatite, 1.5 m across: half-molten rock: pink granite veins folded into tight loops in dark gneiss, each with a black hem

melt = 0.45        # how much pink granite there is
@pixel(units=8, out="t vein hem")
def folds(x, y):
    a = 6.2832 / 8
    big = 0.9 * sin(a * (x + 0.8 * sin(a * y)) + 0.6) + 0.5 * fbm(x, y, 4, 4, 141, 3)
    x1 = x + 0.35 * sin(a * 4 * (y + big)) + 0.3 * fbm(x, y, 2, 2, 142, 4)
    t = y + big + (0.5 + 0.35 * noise(x, y, 4, 4, 143)) * sin(a * 6 * x1) + 0.05 * fbm(x, y, 0.4, 0.4, 144, 4)
    s = t * 1.0 - floor(t * 1.0)
    row = (floor(t) + 16) % 8
    wide = 0.1 + 0.22 * rnd(row, 1, 145) + 0.08 * noise(x, y, 0.9, 0.9, 146)
    return t, wide - abs(s - 0.5), rnd(row, 2, 147)
f = folds()
@pixel(units=8, out="lam")
def lines(x, y, t):
    return noise(x, t, 3, 0.16, 151) + 0.6 * noise(x, t, 1.5, 0.06, 152)
l = lines(f.t)
one = worley(scale=100, bend=0.6, seed=153)
g = tile_random(one.id, seed=154).value
d = fine_detail(size=0.012, specks=0.5, pits=0.08, seed=155)
cut = 0.15 - 0.3 * melt
vein = (f.vein - cut).smoothstep(0, 0.02)
hem = (f.vein - cut + 0.07).smoothstep(0, 0.05) * (1 - vein)
bed = ramp(0.5 + 0.4 * l, [(0.15, "#333234"), (0.45, "#5b5856"), (0.8, "#99918a")])
pink = ramp(g, [(0, "#d6a793"), (0.45, "#e3c6b6"), (0.75, "#b9aea6"), (0.93, "#4a4442")], interpolation="constant")
stone = mix(mix(bed, "#232224", hem * 0.85), pink, vein) * (0.62 + 0.76 * d.tone)
material(relief=0.0012, tile_size=1.5, base=surface(albedo=stone, roughness=0.3 + 0.16 * d.tone, height=0.5 + 0.12 * d.height + 0.04 * vein))
