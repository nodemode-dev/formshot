# Mossy old thatch, 1.6 m across: weathered straw roof gone grey-brown, washed into furrows, cushions of moss spreading over it
moss = 0.55        # how much moss
furrow = 0.5       # how deep the rain has cut
st   = warp(aniso_noise(scale=(200, 8), octaves=4, gain=0.7, seed=1521), amount=0.006, freq=8, seed=1522)
fu   = warp(aniso_noise(scale=(22, 2), octaves=3, gain=0.5, seed=1523), amount=0.02, freq=4, octaves=3, seed=1524)
low  = fu.smoothstep(0.55, 0.3) * furrow
cush = colonies(density=0.35 + 0.65 * fbm(freq=3, octaves=4, seed=1525).smoothstep(0.35, 0.65), size=0.06, amount=0.25 + 0.75 * moss, levels=3, edge=0.4, form="cushion", texture="tufted", grain=0.006, rim_width=0.03, seed=1526)
fuzz = fbm(freq=120, octaves=4, gain=0.95, seed=1527)
stray = scatter(count=900, shape="line", size=0.03, aspect=0.025, angle=90, angle_spread=30, scale=(0.4, 1), seed=1528).height
wall = ramp((0.55 * st + 0.45 * fu).clamp(), [(0.2, "#4d4238"), (0.45, "#7a6c5b"), (0.7, "#a29482"), (0.95, "#b9ac98")]) * (1 - 0.45 * low)
wall = mix(wall, "#b5a27c", 0.6 * stray.smoothstep(0.1, 0.4))
wall = mix(wall, ramp((0.5 * cush.interior + 0.5 * fuzz).clamp(), ["#39451c", "#66752f", "#9aa850"]), cush.mask)
material(relief=0.028, tile_size=1.6, base=surface(albedo=wall, roughness=0.94, height=0.18 * st + 0.45 * fu - 0.2 * low + 0.03 * stray + cush.mask * (0.05 + 0.9 * cush.height + 0.05 * fuzz)))
