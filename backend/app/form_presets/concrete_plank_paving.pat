# Concrete plank paving, 3 m across: long narrow precast planks in a stepped bond that open into tapering strips of grass, plaza park edge
green = 0.6        # grass in the open joints
grime = 0.3        # stains
@pixel(units=16, out="e id open1")
def lay(x, y):
    i = floor(x / 1.3333333)
    a = x - 1.3333333 * i
    s = y + 16 * rnd(i, 1, 3)
    j = floor(s / 8)
    b = s - 8 * j
    jj = j % 2
    long = rnd(i, jj, 5) > 0.45
    cut = 8 - (2.6 + 1.6 * rnd(i, jj, 6)) * long
    e = min(min(a, 1.3333333 - a) - 0.04, min(b - 0.04, cut - 0.04 - b))
    wd = 0
    if b > cut:
        return min(min(b - cut, 8 - b), 9) * -1, 500 + i, 1
    return e, 1 + i + 12 * jj, 0
w    = lay()
own  = tile_random(w.id, seed=2131).value
d    = fine_detail(id=w.id, size=0.02, specks=0.6, pits=0.35, seed=2132)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=2133)
on   = w.e.smoothstep(0.0, 0.03)
slab = mix("#a8a398", "#cbc5b8", own) * (0.55 + 0.9 * d.tone)
slab = mix(slab, "#7d7566", grime * soft.smoothstep(0.45, 0.72))
soil = mix("#4a4230", "#4b5a28", d.tint) * (0.5 + d.tone)
den  = w.open1 * (0.3 + 0.7 * green)
t1   = plants(density=den, habit="grass", count=10000, size=0.045, leaf=0.0022, fullness=0.3, dead=0.2, seed=2134)
t2   = plants(density=den, habit="grass", count=9000, size=0.055, leaf=0.0026, fullness=0.25, dead=0.35, seed=2135)
o1, o3 = t1.height.smoothstep(0.04, 0.1), t2.height.smoothstep(0.04, 0.1)
wall = mix(soil, slab, on)
wall = mix(wall, mix("#4a6424", "#a39a55", t1.dry) * (0.6 + 0.5 * t1.leaf), o1)
wall = mix(wall, mix(mix("#5b7a2c", "#8fa84a", tile_random(t2.id, seed=2136).value), "#c5b571", t2.dry) * (0.6 + 0.5 * t2.leaf), o3)
material(relief=0.018, tile_size=3, base=surface(albedo=wall, roughness=0.9, height=mix(0.18 + 0.1 * d.tint, 0.62 + 0.08 * own + 0.12 * w.e.smoothstep(0, 0.1) + 0.03 * d.height, on) + 0.35 * max(t1.height * o1, t2.height * o3)))
