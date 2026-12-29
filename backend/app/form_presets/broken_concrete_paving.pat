# Broken concrete paving, 2.4 m across: lumps of old broken-up slab laid as a garden path, jagged edges, wide joints full of thyme and gravel
green = 0.55       # thyme in the joints
grime = 0.35       # stains
@pixel(units=9, out="e id")
def lay(x, y):
    u, v = x + 0.35 * fbm(x, y, 2, 2, 2, 2), y + 0.35 * fbm(x, y, 2, 2, 6, 2)
    d, who = cells(u, v, 1.7, 33)
    return d - 0.13 * rnd(floor(who * 999), 1, 3) + 0.05 * fbm(x, y, 0.5, 0.5, 4, 6, 0.6), 1 + floor(who * 9999)
w    = lay()
own  = tile_random(w.id, seed=2121).value
o2   = tile_random(w.id, seed=2122).value
d    = fine_detail(id=w.id, size=0.025, specks=0.55, pits=0.4, seed=2123)
k    = aggregate(size=0.009, smallest=0.003, amount=0.8, large=0.5, proud=0.7, seed=2124)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=2125)
on   = w.e.smoothstep(0.10, 0.12)
brk  = w.e.smoothstep(0.20, 0.13) * on
top  = mix("#9c978c", "#bab4a7", own) * (0.55 + 0.9 * d.tone)
rock = ramp(tile_random(k.id, seed=2126).value, ["#6b655c", "#9c9384", "#c2b8a4", "#84705d"]) * (0.5 + d.tone)
slab = mix(mix(top, "#716a5c", grime * soft.smoothstep(0.45, 0.72)), mix("#8c867a", rock, k.stone), brk)
p    = rocks(size=0.010, smallest=0.003, large=0.4, amount=0.95, rounding=0.3, seed=2127)
grav = ramp(tile_random(p.id, seed=2128).value, ["#8b7f6b", "#b3a68e", "#6b6456"]) * (0.4 + 0.7 * p.height)
cush = colonies(density=(1 - on).blur(0.004), size=0.05, amount=0.25 + 0.75 * green, levels=3, form="cushion", texture="tufted", grain=0.007, rim_width=0.02, seed=2129)
fuzz = fbm(freq=120, octaves=4, gain=0.95, seed=2130)
bud  = scatter(density=cush.mask, count=1500, size=0.004, scale=(0.4, 1), seed=2131).height.smoothstep(0.2, 0.5)
mat  = cush.mask * w.e.smoothstep(0.17, 0.12)
wall = mix(grav, slab, on)
wall = mix(wall, mix(ramp((0.5 * cush.interior + 0.5 * fuzz).clamp(), ["#3d5128", "#6a8447", "#9db673"]), "#a88ab0", 0.8 * bud), mat)
material(relief=0.03, tile_size=2.4, base=surface(albedo=wall, roughness=0.92, height=mix(0.12 + 0.15 * p.height, 0.62 + 0.22 * o2 - 0.35 * brk + 0.12 * brk * k.height + 0.03 * d.height, on) + mat * (1 - 0.8 * on) * (0.1 + 0.3 * cush.height + 0.08 * fuzz)))
