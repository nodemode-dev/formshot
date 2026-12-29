# Toon castle wall, 2 m across: big and small squared blocks fitted together in blue grey, chiselled notches, painted top light, a mossy one here and there
notch = 0.5        # chisel notches on the faces
t    = ashlar(count=(4, 7), course_var=0.6, length_var=0.7, gap=0.01, bevel=0.018, height_var=0.3, corner=0.014, wear=0.3, seed=321)
r    = tile_random(t.id, seed=322).value
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=323), amount=0.03, freq=8, seed=324)
face = t.height.smoothstep(0.05, 0.2)
cut  = scatter(count=int(20 + 160 * notch), shape="line", size=0.028, scale=(0.5, 1), aspect=0.22, angle=25, angle_spread=40, evenness=0.6, softness=0.6, outline="clean", seed=325)
cm   = cut.height.smoothstep(0.1, 0.4) * face
col  = ramp(r, [(0, "#6f7f96"), (0.3, "#8593a6"), (0.55, "#5f6e88"), (0.75, "#94a0ac"), (0.93, "#7f9470")], interpolation="constant")
col  = mix(col * 0.82, col * 1.1, brush.smoothstep(0.47, 0.53))
hh   = t.height
lit  = (hh - hh.offset(shift=(0.004, 0.009))).smoothstep(0.1, 0.4)
sh   = (hh - hh.offset(shift=(-0.004, -0.009))).smoothstep(0.1, 0.4)
col  = mix(mix(col, "#ccd8e2", lit * 0.8), "#3e4860", sh * 0.6)
col  = mix(col, "#46526a", cm * 0.55)
material(relief=0.035, tile_size=2.0, base=surface(albedo=mix("#39404f", col, face), roughness=0.84, height=0.85 * t.height - 0.1 * cm + 0.05 * brush))
