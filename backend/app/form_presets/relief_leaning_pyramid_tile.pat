# Relief tile with leaning pyramids, 80 cm across: square pyramids whose tips lean every way, chalk white satin glaze, facets catch the light
pooling = 0.25      # how dark the glaze lies in the hollows
vary    = 0.4      # how much one tile differs from the next
@pixel(units=5, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 5, floor(y) % 5
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    ox, oy = 0.44 * (rnd(i, j, 11) - 0.5), 0.44 * (rnd(i, j, 12) - 0.5)
    lift = min(min((0.5 - px) / (0.5 - ox), (0.5 + px) / (0.5 + ox)), min((0.5 - py) / (0.5 - oy), (0.5 + py) / (0.5 + oy)))
    return smoothstep(e, 0.004, 0.016), 1 + i + 5 * j, lift
t    = lay()
r    = tile_random(t.id, seed=374).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=76)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=258)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#c9c5ba"), (0.5, "#d6d2c7"), (1.0, "#e2dfd5")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#8a8579", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.1)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.8, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.28 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
