# Red velvet cake, cut side, 16 cm across: deep red open crumb in layers with white cream cheese frosting, moist crumbs dragged by the knife
moist = 0.5        # how moist
depth = 0.5        # depth of the relief
w    = worley(scale=40, bend=0.8, seed=679)
v    = worley(scale=90, bend=0.7, seed=690)
@pixel(units=2, out="cream id")
def layers(x, y):
    v0 = y + 0.035 * noise(x, y, 0.5, 0.3, 697) + 0.012 * noise(x, y, 0.08, 0.08, 706)
    k = floor(v0)
    f = v0 - k - 0.5
    return smoothstep(abs(f), 0.13, 0.115), 1 + k % 2
l    = layers()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=714)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=725)
hole = (0.33 - w.f1).smoothstep(0, 0.2) * (tile_random(w.id, seed=732).value - 0.35).smoothstep(0, 0.1)
hol2 = (0.36 - v.f1).smoothstep(0, 0.2)
drag = aniso_noise(scale=(60, 5), octaves=3, gain=0.6, seed=741)
bits = scatter(density=l.cream, count=300, shape="chip", size=0.006, scale=(0.2, 1), seed=749)
crumb = ramp(0.5 * fine + 0.3 * soft + 0.3 * (1 - max(hole, 0.6 * hol2)), [(0.2, "#5a0f14"), (0.5, "#8f1c20"), (0.8, "#b3342f"), (1, "#c9574b")])
icing = mix("#e2d9c8", "#f0ece2", 0.6 * drag + 0.4 * soft)
material(relief=0.016, tile_size=0.16, base=surface(albedo=mix(crumb, mix(icing, "#a83230", bits.height.smoothstep(0.2, 0.5)), l.cream),
    roughness=mix(0.85 - 0.25 * moist, 0.35 + 0.15 * drag, l.cream), height=(mix(0.75 - 0.5 * hole - 0.25 * hol2 + 0.15 * fine, 0.72 + 0.1 * drag + 0.12 * bits.height, l.cream)) * (0.4 + 1.2 * depth)))
