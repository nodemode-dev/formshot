# Sprayed wall, 2.4 m across: fat lines and fills over each other, soft overspray, drips, brick joints showing through
drips_ = 0.5       # runs of paint
t    = tiles(count=(10, 28), row_offset=0.5, gap=0.004, bevel=0.004, height_var=0.1, wear=0.5, seed=1)
def tag(n, w, seed):
    return scratches(count=n, length=(0.25, 0.5), width=w, angle_spread=180, curve=1.0, depth=(0.9, 1), profile="round", seed=seed)
l1, l2, l3, l4 = tag(5, 0.1, 1), tag(7, 0.07, 2), tag(9, 0.035, 3), tag(12, 0.02, 4)
m1, m2, m3, m4 = l1.smoothstep(0.35, 0.45), l2.smoothstep(0.35, 0.45), l3.smoothstep(0.3, 0.45), l4.smoothstep(0.3, 0.5)
mist = fbm(freq=128, octaves=3, gain=1.0, seed=5)
haze = max(l1.blur(0.015), l2.blur(0.012)).clamp() * mist.smoothstep(0.42, 0.62)
run  = trickle(m2, length=0.16, spacing=0.014, chance=0.35 * drips_, width=0.005, seed=6).out.smoothstep(0.3, 0.6)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.4, seed=7)
wall = mix("#8c857b", "#aaa398", d.tone)
col  = mix(wall, "#3f9fb0", haze * 0.45)
col  = mix(mix(col, "#22b3c4", m1), "#e8447c", max(m2, run))
col  = mix(mix(col, "#f3c22e", m3), "#1d1d22", m4)
painted = max(max(m1, m2), max(m3, m4))
material(relief=0.005, tile_size=2.4, base=surface(albedo=col * (0.7 + 0.6 * d.tone) * (1 - 0.25 * t.edge), roughness=0.88 - 0.4 * painted, height=0.8 * t.height + 0.12 * d.height * (1 - 0.5 * painted) + 0.05 * run))
