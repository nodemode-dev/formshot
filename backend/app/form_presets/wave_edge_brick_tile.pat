# Undulating brick tile, 80 cm across: long tiles with wavy sides nest into each other, cream, oat and cocoa glaze, soft pillowed face
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.8      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    z = 2 * y + 0.3 * sin(6.2831853 * x)
    j = floor(z)
    u = x + 0.5 * (j % 2)
    i = floor(u)
    f = z - j
    e = min(min(f, 1 - f) * 0.36, min(u - i, i + 1 - u))
    lift = 0.4 + 0.5 * smoothstep(e, 0.02, 0.2)
    return smoothstep(e, 0.012, 0.052), 1 + (i + 8) % 4 + 4 * ((j + 16) % 8), lift
t    = lay()
r    = tile_random(t.id, seed=670).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=500)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=186)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (r - 0.5)).clamp(), [(0.0, "#6b4a38"), (0.5, "#c2a684"), (1.0, "#dccfb4")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#4f3a2c", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.014, tile_size=0.8, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.12 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
