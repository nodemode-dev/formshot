# Oil spot glaze tile, 40 cm across: silver and rust flecks float in glossy black, thick rolled rims, tenmoku stoneware
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    e = 0.5 - (abs(px) ** 5 + abs(py) ** 5) ** 0.2
    lift = 0.55 + 0.4 * smoothstep(e, 0.0, 0.07) - 0.35 * smoothstep(e, 0.05, 0.16)
    return smoothstep(e, 0.012, 0.042), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=575).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=601)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=851)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#26211f"), (0.5, "#2b2623"), (1.0, "#332b27")]) * (0.8 + 0.4 * d.tone)
big  = scatter(count=700, size=0.014, scale=(0.35, 1), evenness=0.5, softness=0.35, seed=521).height
fine = scatter(count=2600, size=0.0055, scale=(0.4, 1), evenness=0.4, softness=0.3, seed=522).height
spot = max(big, fine).smoothstep(0.25, 0.6)
glaze = mix(glaze, mix("#8f8d86", "#8a5a34", fbm(freq=5, octaves=4, seed=523).smoothstep(0.42, 0.6)) * (0.8 + 0.4 * d.tone), spot * 0.85)
glaze = mix(glaze, "#1e1b1a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#7a4a2a", top * 0.6)
joint = mix("#5d574e", "#7d766b", d.tint)
material(relief=0.01, tile_size=0.4, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.08 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
