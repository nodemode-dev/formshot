# Oiled nubuck, 30 cm across: olive hide scratched pale, soft dents, a dark band where it was handled
pullup = 0.5       # pale pull-up marks
grain = worley(scale=130, bend=0.6, seed=1).border.smoothstep(0, 0.3)
soft = fbm(freq=4, octaves=8, gain=0.66, seed=2)
nap  = fbm(freq=128, octaves=5, gain=1.0, seed=3)
scar = scratches(count=int(90 + 200 * pullup), length=(0.02, 0.22), width=0.0022, width_var=0.6, angle_spread=180, curve=0.4, breakup=0.3, seed=4)
dent = fbm(freq=9, octaves=4, gain=0.5, seed=5)
oil  = soft.smoothstep(0.55, 0.75)
col  = mix("#4a4a2c", "#7f7b4e", 0.4 * soft + 0.4 * nap + 0.2 * grain)
col  = mix(mix(col, "#33321f", oil * 0.5), "#b0a878", scar * pullup)
material(relief=0.004, tile_size=0.3, base=surface(albedo=col, roughness=0.86 - 0.22 * oil + 0.05 * scar, height=0.5 * dent + 0.16 * grain + 0.16 * nap - 0.12 * scar))
