# Spark-eroded steel, 8 mm across: the matt grey skin that EDM leaves, melted craters with raised rims over each other in every size
coarse = 0.5       # depth of the craters
def crater(f, w):
    return (f - w).smoothstep(-0.12, 0) * (0.35 - (f - w)).smoothstep(0, 0.35) + (f / w).clamp().pow(2) * 0.55 * (w - f).threshold(0) - (w - f).threshold(0) * 0.5
a    = worley(scale=13, bend=0.25, seed=324)
b    = worley(scale=24, bend=0.25, seed=331)
c    = worley(scale=52, bend=0.3, seed=338)
ra, rb = tile_random(a.id, seed=345).value, tile_random(b.id, seed=352).value
h    = crater(a.f1, 0.42) * ra + 0.55 * crater(b.f1, 0.4) * rb + 0.25 * crater(c.f1, 0.4)
ball = scatter(count=240, size=0.007, scale=(0.4, 1), profile="dome", softness=1, seed=359)
fine = fbm(freq=80, octaves=4, gain=0.85, seed=366)
soot = fbm(freq=5, octaves=7, gain=0.65, seed=373)
material(relief=0.022, tile_size=0.008, base=surface(albedo=mix("#85878a", "#bfc1c2", (0.5 + 0.5 * h + 0.3 * fine - 0.3 * soot).clamp()) , metallic=1, roughness=0.42 + 0.14 * fine + 0.1 * soot, height=coarse * h + 0.3 * ball.height + 0.04 * fine))
