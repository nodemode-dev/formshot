# Raw chipboard, 30 cm across: flat pressed wood flakes and crumbs of every size in amber glue, sanded sheet edge to edge
coarse= 0.5  # share of large flakes
def chips(n, size, asp, s1):
    return scatter(count=n, shape="chip", size=size, scale=(0.35, 1), aspect=asp, angle_spread=360, value=(0.1, 1), profile="flat", rough=0.8, seed=s1)
a    = chips(int(300 + 900 * coarse), 0.028, 0.4, 2569)
b    = chips(3000, 0.014, 0.3, 2591)
c    = chips(9000, 0.006, 0.4, 7093)
pa   = a.height.threshold(0.35)
pb   = b.height.threshold(0.3)
me   = mix_id(mix_id(c.id, b.id, pb), a.id, pa)
r, s = tile_random(me, seed=5996).value, tile_random(me, seed=6810).value
v    = mix(mix(c.uv.y, b.uv.y, pb), a.uv.y, pa)
fib  = 0.5 + 0.5 * sin(v * (16 + 20 * s) + 6 * r)
d    = fine_detail(id=me, size=0.012, specks=0.5, pits=0.35, seed=624)
lvl  = mix(mix(0.3 * c.height, 0.3 + 0.35 * b.height, pb), 0.6 + 0.4 * a.height, pa)
rim  = edge_detect(lvl, width=0.002).smoothstep(0.05, 0.3)
wood = ramp(r, [(0, "#8f6535"), (0.25, "#b98a50"), (0.55, "#cfa669"), (0.8, "#dfc08a"), (0.93, "#7a4c28"), (1, "#c79a5c")]) * (0.66 + 0.16 * fib + 0.45 * d.tone)
material(relief=0.0009, tile_size=0.3, base=surface(albedo=mix(wood, "#6b4522", rim * 0.5), roughness=0.68 + 0.1 * d.tone, height=0.5 + 0.2 * lvl + 0.05 * fib - 0.25 * d.pits - 0.1 * rim))
