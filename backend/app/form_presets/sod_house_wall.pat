# Sod house wall, 1.8 m across: prairie turf cut in long bricks and stacked grass side down, root-bound, crumbling, dry grass hanging from every joint
grass = 0.6        # dry grass in the joints
roots = 0.5        # roots in the cut faces
m    = masonry(count=(3, 9), wear=0.95, mortar=0.12, gap=0.012, rounding=0.012, uneven=0.9, length_var=0.35, course_var=0.3, seed=831)
d    = fine_detail(id=m.id, size=0.03, specks=0.6, pits=0.7, seed=832)
crumb = fbm(freq=60, octaves=6, gain=0.85, seed=833)
root = scatter(count=3600, shape="line", size=0.024, aspect=0.02, scale=(0.4, 1), angle=90, angle_spread=120, seed=834).height
rt   = (root - 0.85 + 0.6 * roots).smoothstep(0, 0.1) * (1 - m.gap)
soil = palette(id=m.id, colors=["#574634", "#6b563e", "#4a3e31", "#7d6749"], size=0.08, seed=835) * (0.4 + 0.7 * d.tone + 0.6 * crumb)
soil = mix(soil, "#a08a63", rt * 0.75) * (1 - 0.5 * m.gap)
hang = plants(density=(m.gap.blur(0.004).offset(shift=(0, 0.018)) * 3 * (0.3 + 0.7 * grass)).clamp(), habit="grass", count=5200, size=0.085, leaf=0.0048, fullness=0.5, lean=0.6, angle=90, dead=0.8, seed=836)
on   = hang.height.smoothstep(0.05, 0.12)
wall = mix(soil, mix("#7c8040", "#cdb679", hang.dry) * (0.6 + 0.6 * hang.leaf), on)
material(relief=0.05, tile_size=1.8, base=surface(albedo=wall, roughness=0.95, height=m.height + 0.2 * crumb + 0.08 * d.height + 0.04 * rt + 0.45 * hang.height))
