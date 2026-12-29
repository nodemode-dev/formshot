# Toon grass, 1 m across: flat bright greens in three steps, clumped blades with dark roots, little yellow flowers
flowers = 0.4      # number of flowers
def tufts(n, size, seed):
    return scatter(count=n, shape="tuft", size=size, scale=(0.7, 1), angle=-90, angle_spread=30, evenness=0.8, value=(0.4, 1), seed=seed)
a, b, c = tufts(190, 0.075, 1), tufts(220, 0.075, 2), tufts(240, 0.075, 3)
soft = fbm(freq=3, octaves=3, gain=0.45, seed=4)
base_ = mix("#3f8f3a", "#58ab45", soft.smoothstep(0.45, 0.5))
f    = scatter(count=int(60 * flowers), size=0.016, scale=(0.8, 1), profile="flat", evenness=0.7, seed=5)
eye  = scatter(count=int(60 * flowers), size=0.006, scale=(0.8, 1), profile="flat", evenness=0.7, seed=5)
material(relief=0.03, tile_size=1.0, base=surface(albedo=base_, roughness=0.9, height=0.2 * soft), layers=[
    layer("dark tufts", surface(albedo="#2f7a35", roughness=0.85, height=0.25 + 0.25 * c.height), mask=c.height.smoothstep(0.05, 0.12), height=replace(level=0, scale=1)),
    layer("mid tufts", surface(albedo="#57b347", roughness=0.85, height=0.45 + 0.25 * b.height), mask=b.height.smoothstep(0.05, 0.12), height=replace(level=0, scale=1)),
    layer("light tufts", surface(albedo="#93d85a", roughness=0.85, height=0.65 + 0.25 * a.height), mask=a.height.smoothstep(0.05, 0.12), height=replace(level=0, scale=1)),
    layer("flowers", surface(albedo=mix("#fff3c4", "#f2b632", eye.height.smoothstep(0.1, 0.3)), roughness=0.8, height=0.95), mask=f.height.smoothstep(0.1, 0.2), height=replace(level=0, scale=1), small=True),
])
