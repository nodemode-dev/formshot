# Welded ship plate, 2 m across: primer-grey steel in big plates, beads along the seams, blue heat and hungry-horse dents
dents = 0.5        # sag of the plates between frames
wx   = weld_seam(start=(0, 0.5), end=(1, 0.5), width=0.012, ripple_spacing=0.004, seed=1)
wy   = weld_seam(start=(0.5, 0), end=(0.5, 1), width=0.012, ripple_spacing=0.004, seed=2)
bead = max(wx.height, wy.height)
at   = tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv
near = max((0.05 - abs(at.y - 0.5)).smoothstep(0, 0.05), (0.05 - abs(at.x - 0.5)).smoothstep(0, 0.05))
frame = waves(shape="sine", freq=(4, 0)) * waves(shape="sine", freq=(0, 2))
soft = fbm(freq=4, octaves=9, gain=0.68, seed=3)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=4)
rust = (soft + 0.25 * near - 0.72).smoothstep(0, 0.12)
paint = mix("#6c7274", "#8b9193", 0.5 * d.tone + 0.5 * soft)
burn = mix(paint, "#4d4a52", near * 0.6)
material(relief=0.012, tile_size=2.0, base=surface(albedo=mix(burn, mix("#6e3d24", "#a3653c", d.tone), rust * 0.8), roughness=0.62 + 0.14 * d.tone + 0.1 * rust, height=0.35 + 0.3 * dents * (1 - frame) + 0.45 * bead + 0.04 * d.height))
