# Toon desert sand, 2 m across: long wind ripples that fork and join, a bright crest and a soft plum shadow on each, a few half buried stones
stones = 0.3       # half buried stones
warpv = vec2(0 * fbm(freq=2, seed=450), fbm(freq=2, octaves=3, gain=0.42, seed=451) - 0.5)
w    = warp(waves(shape="saw", freq=(1, 9), softness=0.09), by=warpv, amount=0.42)
brush = warp(fbm(freq=7, octaves=3, gain=0.45, seed=452), amount=0.03, freq=5, seed=453)
col  = ramp(w, [(0, "#c98f62"), (0.22, "#dcab70"), (0.5, "#e9c484"), (0.8, "#f0d79e")], interpolation="constant")
col  = mix(col, "#b57a68", (w - 0.14 * brush).smoothstep(0.06, 0.02) * 0.7)
crest = w.smoothstep(0.9, 0.95)
col  = mix(col, "#f0e4bc", crest * brush.smoothstep(0.38, 0.45))
p    = scatter(count=int(3 + 70 * stones), shape="pebble", size=0.04, scale=(0.3, 1), softness=1, evenness=0.5, rough=0.15, value=(0.5, 1), seed=454)
pm   = (p.height - 0.35 * w).smoothstep(0.05, 0.08)
st   = mix("#a07a72", "#c49c88", p.height.smoothstep(0.5, 0.55))
material(relief=0.045, tile_size=2.0, base=surface(albedo=mix(col, st, pm), roughness=0.86 - 0.05 * crest, height=max(0.62 * w.pow(1.3) + 0.04 * brush, 0.85 * p.height * pm)))
