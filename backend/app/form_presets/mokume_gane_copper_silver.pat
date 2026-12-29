# Mokume gane, 8 cm across: wood-grain metal of copper, silver and dark bronze sheets, carved and rolled flat into knots and long figure
sheets = 5         # sheets in the stack (3 to 9)
hill = warp(aniso_noise(scale=(3, 7), octaves=2, gain=0.35, seed=395), amount=0.03, freq=5, octaves=2, seed=402).auto_levels()
knot = scatter(count=14, size=0.1, scale=(0.4, 1), softness=1, evenness=0.7, seed=409)
f    = (hill + 0.45 * knot.height) * sheets
rag  = f + 0.05 * fbm(freq=40, octaves=4, gain=0.7, seed=416)
col  = ramp(rag.fract(), [(0, "#d39070"), (0.3, "#dcdad4"), (0.42, "#94817b"), (0.62, "#c67f5f"), (0.8, "#e4e1da"), (0.93, "#a3867a")], interpolation="constant")
seam = fbm(freq=100, octaves=3, gain=0.9, seed=423)
old  = 0.3         # soft tarnish
haze = fbm(freq=4, octaves=8, gain=0.67, seed=430).smoothstep(0.45, 0.75) * old
material(relief=0.002, tile_size=0.08, base=surface(albedo=mix(col * (0.93 + 0.12 * seam), "#96705c", haze * 0.7), metallic=1, roughness=0.2 + 0.1 * seam + 0.25 * haze, height=0.5 + 0.18 * (0.5 + 0.5 * sin(rag * 6.2832)) + 0.04 * seam))
