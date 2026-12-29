# Charcoal on paper, 30 cm across: hatching in layers, smudges from the hand, the tooth of the sheet left white
dark = 0.6         # weight of the drawing
tooth = fbm(freq=80, octaves=4, gain=0.72, seed=1)
zone = fbm(freq=3, octaves=4, gain=0.5, seed=2)
def hatch(angle, seed):
    return scratches(count=1500, length=(0.06, 0.26), width=0.0055, width_var=0.5, angle=angle, angle_spread=10, curve=0.15, taper=0.5, profile="round", seed=seed)
h1, h2, h3 = hatch(35, 3), hatch(-30, 4), hatch(80, 5)
line = h1 * zone.smoothstep(0.35, 0.5) + 0.9 * h2 * zone.smoothstep(0.48, 0.62) + 0.9 * h3 * zone.smoothstep(0.58, 0.72)
grain_ = (line * 1.3 + tooth - 0.72).smoothstep(0, 0.3) * line.smoothstep(0.05, 0.25)
smudge = warp(zone, amount=0.05, freq=4, octaves=3, seed=6).smoothstep(0.42, 0.8) * 0.5
paper = mix("#dcd5c4", "#f0ebdf", tooth)
col  = mix(mix(paper, "#8d8984", smudge * dark), "#2a2827", (grain_ * (0.4 + dark)).clamp() * 0.92)
material(relief=0.003, tile_size=0.3, base=surface(albedo=col, roughness=0.92 - 0.1 * grain_, height=0.8 * tooth + 0.08 * grain_))
