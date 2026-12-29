# Petrified wood, 60 cm across: growth rings turned to agate, red, ochre and smoky blue, cracks filled with quartz
quartz_ = 0.5      # width of the quartz veins
@pixel(units=1, out="ring")
def trunk(x, y):
    px, py = x - 0.5, y - 0.5
    qx, qy = abs(px), abs(py)
    r = (qx ** 4 + qy ** 4 + 1.0 * qx * qx * qy * qy) ** 0.25
    return r * 2
ring = warp(trunk(), amount=0.07, freq=3, octaves=5, seed=1)
line = 0.5 + 0.5 * sin(ring * 6.2832 * 17 + 3 * fbm(freq=6, octaves=5, seed=2))
soft = fbm(freq=4, octaves=8, gain=0.64, seed=3)
d    = fine_detail(size=0.02, specks=0.4, pits=0.1, seed=4)
hue  = palette(colors=[(0, "#7a2f22"), (0.25, "#b9672e"), (0.45, "#d8a55a"), (0.62, "#6b5a55"), (0.8, "#4f5d6e"), (1, "#a8432c")], size=0.24, blend=0.8, seed=5)
wood = hue * (0.45 + 0.5 * line + 0.6 * d.tone)
net  = fractures(mode="network", scale=6, width=0.001 + 0.01 * quartz_, width_var=0.9, wiggle=0.4, branches=0.7, rough=0.5, seed=6).depth
quartz = mix("#cfd3d6", "#e9e4da", d.tint)
material(relief=0.001, tile_size=0.6, base=surface(albedo=mix(wood, quartz, net.smoothstep(0.1, 0.4)), roughness=0.14 + 0.14 * soft, height=0.5 + 0.12 * d.height + 0.08 * line - 0.1 * net))
