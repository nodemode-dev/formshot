# Boulder beach, 3.5 m across: huge sea-rounded stones like eggs, speckled granite and banded ones, smooth and stacked
wet  = 0.35        # wet from the spray
p    = rocks(size=0.19, smallest=0.075, large=1, amount=1, patchy=0, chunky=0.85, rough=0, rounding=1, seed=111)
r, s = tile_random(p.id, seed=112).value, tile_random(p.id, seed=113).value
spk  = worley(scale=150, bend=0.4, seed=114)
gr   = tile_random(spk.id, seed=115).value
d    = fine_detail(id=p.id, size=0.03, specks=0.3, pits=0.15, seed=116)
band = (0.09 - abs(fract((p.uv.x * (s - 0.3) + p.uv.y) * 1.4 + r) - 0.5)).smoothstep(0, 0.04)
body = ramp(r, ["#a59f98", "#7f858a", "#b89c8a", "#8e8a7e", "#c4beb4", "#6c6f74"])
spec = mix(mix(body, "#3c3c3e", (gr - 0.78).smoothstep(0, 0.02) * 0.75), "#e6e0d6", (0.2 - gr).smoothstep(0, 0.02) * 0.6)
st   = mix(spec, "#ded5c6", band * (s - 0.6).smoothstep(0, 0.05) * 0.8) * (0.65 + 0.6 * d.tone)
low  = p.height.smoothstep(0.42, 0.12)
st   = mix(st, "#3f4238", low * 0.6) * (1 - 0.3 * wet * low.blur(0.02))
material(relief=0.17, tile_size=3.5, base=surface(albedo=mix(st, "#2c2b28", p.ground), roughness=0.6 - 0.35 * wet * low + 0.12 * d.tone, height=p.height + 0.003 * d.height))
