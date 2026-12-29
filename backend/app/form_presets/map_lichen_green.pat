# Map lichen, 15 cm across: acid yellow-green islands cracked like dry mud, ruled off from each other by black border lines on dark rock

cover = 0.7        # how much rock is covered
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="d who bare")
def countries(x, y):
    px, py = x + 0.14 * fbm(x, y, 0.8, 0.8, 4201, 4), y + 0.14 * fbm(x, y, 0.8, 0.8, 4202, 4)
    d1, w1 = cells(px, py, 1.35, 4203)
    return d1, w1, 1 if w1 > 0.35 + 0.65 * cover else 0
c    = countries()
a    = worley(scale=44, bend=0.35, seed=4205)
grey = scatter(count=420, shape="disc", size=0.007, scale=(0.3, 1), outline="natural", seed=4206)
rock = palette(colors=[(0, "#5b5a5c"), (0.4, "#79777a"), (0.75, "#4a494c"), (1, "#8f8a88")], size=0.06, speckle=0.7, seed=4207)
d    = fine_detail(size=0.03, specks=0.5, pits=0.4, cracks=0.2, seed=4208)
line = c.d.smoothstep(0.09, 0.05)
isle = a.border.smoothstep(0.02, 0.13) * (1 - line) * (1 - c.bare)
tint = ramp(0.7 * c.who + 0.3 * a.id, [(0, "#a9ae3a"), (0.4, "#c3c94c"), (0.65, "#d8d878"), (0.85, "#93a03c"), (1, "#b8bfa0")])
black = max(line, (1 - c.bare) * (1 - a.border.smoothstep(0.02, 0.13)))
col  = mix(mix(rock, "#2a2826", black * 0.92), tint, isle) * (0.62 + 0.75 * d.tone)
col  = mix(col, "#262422", grey.height.smoothstep(0.1, 0.4) * isle * 0.9)
bumps = fbm(freq=4, octaves=7, gain=0.6, seed=4209)
material(relief=0.024 * (0.5 + depth), tile_size=0.15, base=surface(albedo=col, roughness=0.86, height=0.45 * bumps + 0.24 * isle - 0.05 * line + 0.05 * grey.height * isle + 0.06 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
