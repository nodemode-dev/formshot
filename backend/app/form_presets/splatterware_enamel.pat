# Splatterware enamel, 20 cm across: camp kitchen enamel, midnight blue flecked with white drops and commas, thick glass gloss, one old chip
flecks = 0.5       # how much white was thrown
a    = scatter(count=int(120 + 500 * flecks), size=0.016, scale=(0.12, 1), profile="dome", softness=0.4, rough=0.5, outline="natural", seed=146)
b    = scatter(count=int(700 + 2200 * flecks), size=0.0045, scale=(0.2, 1), profile="dome", softness=0.4, seed=153)
c    = scatter(count=70, shape="line", size=0.022, scale=(0.3, 1), aspect=0.2, softness=0.4, seed=160)
sp   = warp(max(max(a.height, c.height), b.height), amount=0.003, freq=30, octaves=2, seed=167)
on   = sp.smoothstep(0.25, 0.4)
rim  = sp.smoothstep(0.08, 0.25) * (1 - on)
soft = fbm(freq=6, octaves=4, gain=0.5, seed=174)
hit  = scatter(count=5, size=0.03, scale=(0.3, 1), profile="cone", softness=1, rough=1, outline="natural", seed=181).height
nick = hit.smoothstep(0.3, 0.36)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=188)
blue = mix("#1f2f63", "#2e4486", soft)
material(relief=0.004, tile_size=0.2, base=surface(albedo=mix(mix(mix(blue, "#7f93c4", rim * 0.5), "#eceae4", on), mix("#2a2a2e", "#5b4238", fine), nick), metallic=0, roughness=mix(0.07 + 0.05 * soft, 0.6, nick), height=0.6 + 0.15 * soft + 0.14 * sp.clamp() - 0.35 * nick))
