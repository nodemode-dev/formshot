# Windswept marram grass, 1 m across: long thin blades combed flat by the wind, silver-green and straw, pale sand showing where they part

straw = 0.4        # share of dry blades
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
thick = 0.6        # how thickly it grows
where = fbm(freq=3, octaves=4, gain=0.55, seed=5151).smoothstep(0.62 - 0.5 * thick, 0.75 - 0.5 * thick)
a    = plants(habit="grass", density=where, count=420, size=0.2, scale=(0.5, 1), leaf=0.012, fullness=0.6, upright=0.1, dead=straw, lean=0.85, angle=20, seed=5152)
b    = plants(habit="grass", density=where, count=330, size=0.2, scale=(0.5, 1), leaf=0.011, fullness=0.5, upright=0.15, dead=straw, lean=0.75, angle=5, seed=5153)
r, s = tile_random(a.id, seed=5154).value, tile_random(b.id, seed=5155).value
d    = fine_detail(size=0.03, specks=0.5, pits=0.1, seed=5156)
rip  = warp(waves(shape="sine", freq=(3, 14)), amount=0.05, freq=3, seed=5157)
sand = mix("#b59f76", "#d6c49c", 0.5 * d.tint + 0.5 * rip) * (0.62 + 0.6 * d.tone)
low  = mix(ramp(r, [(0, "#5a7048"), (0.6, "#7f9465"), (1, "#a3b588")]), "#c2a970", a.dry) * (0.4 + 0.35 * a.tip + 0.3 * a.height)
high = mix(ramp(s, [(0, "#7d9462"), (0.6, "#a3b685"), (1, "#c3cfa8")]), "#dfca93", b.dry) * (0.62 + 0.45 * b.tip)
h    = max(max(0.12 * rip + 0.05 * d.height, a.leaf * (0.18 + 0.35 * a.height)), b.leaf * (0.45 + 0.5 * b.height))
material(relief=0.07 * (0.5 + depth), tile_size=1.0, base=surface(albedo=mix(mix(sand, low, a.leaf), high, b.leaf), roughness=mix(0.92, 0.5, max(a.leaf, b.leaf)), height=h), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
