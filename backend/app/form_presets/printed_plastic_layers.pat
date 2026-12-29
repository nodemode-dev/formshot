# 3D-printed plastic, 6 cm across: stacked filament beads, a seam that wanders, tiny blobs and one shifted layer
fault = 0.4        # blobs and wobble
@pixel(units=60, out="height id")
def beads(x, y):
    v = y + 0.12 * noise(x, y, 14, 2, 3)
    j = floor(v)
    f = v - j - 0.5
    return sqrt(max(1 - (f / 0.54) ** 2, 0)), 1 + (j + 60) % 60
b    = beads()
r, s = tile_random(b.id, seed=1).value, tile_random(b.id, seed=2).value
seam = (0.012 - abs(tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv.x - 0.5 + 0.02 * (s - 0.5))).smoothstep(0, 0.012)
blob = scatter(count=int(120 * fault), size=0.007, scale=(0.3, 1), softness=1, seed=3)
flow = aniso_noise(scale=(16, 256), octaves=3, gain=0.6, seed=4)
col  = mix("#c2491c", "#ee7a3a", 0.5 * b.height + 0.25 * flow + 0.15 * r)
material(relief=0.0085, tile_size=0.06, base=surface(albedo=col, roughness=0.3 + 0.12 * flow + 0.08 * r, height=0.75 * b.height + 0.1 * r * fault + 0.2 * seam * b.height + 0.25 * blob.height + 0.02 * flow))
