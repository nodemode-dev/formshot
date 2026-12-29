# Painted hills, 60 m across: banded clay hills, red, ochre and grey beds that bend into every gully, seen from the air
gullies = 0.6      # depth of the gullies
@pixel(units=8, out="h bed")
def hills(x, y):
    wx = x + 0.3 * noise(x, y, 2, 2, 61)
    big = 0.5 + 0.5 * cos(6.2832 * wx * 2 / 8 + 1.6 * noise(x, y, 4, 4, 63))
    rib = abs(noise(wx, y, 0.9, 3, 64)) + 0.4 * abs(noise(wx, y, 0.4, 1.5, 65)) + 0.12 * abs(noise(wx, y, 0.15, 0.6, 66))
    h = 0.62 * big + 0.42 * rib
    b = y * 3 / 8 + 0.75 * h
    return h, b - floor(b)
t    = hills()
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=67)
bed  = ramp(t.bed, [(0, "#a8483a"), (0.16, "#b9604a"), (0.2, "#d9c08d"), (0.33, "#cfa866"), (0.37, "#8d3b33"), (0.5, "#a34a3a"), (0.54, "#9d9a8b"), (0.62, "#b9b3a0"), (0.66, "#c98f4f"), (0.8, "#d8b777"), (0.84, "#6f4540"), (0.9, "#8a5148"), (0.94, "#e0d0aa"), (1, "#a8483a")])
low  = 1 - cavity(t.h, radius=0.012, strength=12)
col  = mix(bed * (0.6 + 0.8 * d.tone), "#8c6a52", low * 0.4)
material(relief=0.09, tile_size=60, base=surface(albedo=col, roughness=0.95, height=t.h * (0.4 + gullies) + 0.04 * d.height))
