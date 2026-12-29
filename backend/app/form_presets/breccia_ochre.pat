# Ochre breccia, 1.2 m across: sharp fragments of three marbles set in golden cement, sawn and polished
crowd = 0.6        # how tightly the fragments sit
a    = worley(scale=6, bend=0.3, seed=1)
b    = worley(scale=16, bend=0.3, seed=2)
c    = worley(scale=40, bend=0.3, seed=3)
ra, rb, rc = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value, tile_random(c.id, seed=6).value
g    = 0.24 - 0.16 * crowd
ma   = (a.border - g * ra).smoothstep(0.02, 0.03) * (0.72 - ra).smoothstep(0, 0.01)
mb   = (b.border - g * rb).smoothstep(0.03, 0.045) * (0.85 - rb).smoothstep(0, 0.01)
mc   = (c.border - g * rc).smoothstep(0.05, 0.08) * (0.7 - rc).smoothstep(0, 0.01)
pick = [(0, "#e2d8c4"), (0.3, "#b9ab95"), (0.55, "#8f5b46"), (0.75, "#5a4a42")]
d    = fine_detail(size=0.02, specks=0.4, pits=0.06, seed=7)
vein = fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=8).smoothstep(0.7, 1)
bed  = mix("#a9762f", "#d0a254", fbm(freq=20, octaves=6, gain=0.7, seed=9)) * (0.6 + 0.8 * d.tone)
s1   = mix(bed, ramp(rc / 0.7, pick, interpolation="constant"), mc)
s2   = mix(s1, ramp(rb / 0.85, pick, interpolation="constant"), mb)
s3   = mix(s2, ramp(ra / 0.72, pick, interpolation="constant"), ma)
stone = mix(s3 * (0.7 + 0.6 * d.tone), "#efe7d6", vein * max(ma, mb) * 0.45)
material(relief=0.0005, tile_size=1.2, base=surface(albedo=stone, roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.12 * d.height))
