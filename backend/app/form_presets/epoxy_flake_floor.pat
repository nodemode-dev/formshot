# Epoxy flake floor, 30 cm across: garage floor broadcast with vinyl chips, grey, white, black and rust-red, flat under thick clear epoxy
chips = 0.7        # how densely the chips lie
a    = worley(scale=30, bend=0.45, seed=817)
b    = worley(scale=52, bend=0.45, seed=824)
c    = worley(scale=90, bend=0.45, seed=831)
ra, rb, rc = tile_random(a.id, seed=838).value, tile_random(b.id, seed=845).value, tile_random(c.id, seed=852).value
sa, sb, sc = tile_random(a.id, seed=859).value, tile_random(b.id, seed=866).value, tile_random(c.id, seed=873).value
ona  = (0.6 * chips - ra).threshold(0) * a.border.smoothstep(0.02, 0.04)
onb  = (0.85 * chips - rb).threshold(0) * b.border.smoothstep(0.02, 0.05)
onc  = (chips - rc).threshold(0) * c.border.smoothstep(0.03, 0.08)
def tint(v):
    return ramp(v, [(0, "#8d9092"), (0.28, "#c6c7c4"), (0.45, "#4c4f53"), (0.6, "#e9e7df"), (0.76, "#a5a19a"), (0.9, "#8a4a38")], interpolation="constant")
col  = mix(mix(mix("#77797a", tint(sc), onc), tint(sb), onb), tint(sa), ona)
wave = fbm(freq=9, octaves=3, gain=0.45, seed=880)
scuffs = scratches(count=110, length=(0.02, 0.2), width=0.0008, angle_spread=180, curve=0.3, seed=887)
dust = fbm(freq=5, octaves=8, gain=0.67, seed=894).smoothstep(0.5, 0.75)
material(relief=0.0015, tile_size=0.3, base=surface(albedo=mix(col, "#b3aca0", 0.25 * dust), metallic=0, roughness=0.1 + 0.2 * scuffs + 0.25 * dust, height=0.5 + 0.3 * wave + 0.05 * max(ona, onb) - 0.08 * scuffs))
