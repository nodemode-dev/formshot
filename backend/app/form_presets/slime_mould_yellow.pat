# Many-headed slime mould, 15 cm across: egg-yellow veins branching and joining over rotten wood, swelling into a creeping fan at the front

hunger = 0.5       # thin veins or fat fans
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h net")
def slime(x, y):
    px = x + 0.3 * fbm(x, y, 1.3, 1.3, 4371, 4)
    py = y + 0.3 * fbm(x, y, 1.3, 1.3, 4372, 4)
    front = noise(x, y, 2.6, 2.6, 4373)
    d1, w1 = cells(px, py, 1.3, 4374)
    d2, w2 = cells(px, py, 0.5, 4376)
    d3, w3 = cells(px, py, 0.2, 4378)
    t1 = 0.045 + 0.05 * (0.5 + 0.5 * noise(x, y, 0.9, 0.9, 4380))
    a = sqrt(clamp(1 - d1 / t1, 0, 1))
    b = sqrt(clamp(1 - d2 / (0.045 * smoothstep(front, -0.35, 0.2) + 0.001), 0, 1)) * smoothstep(front, -0.3, 0.0)
    fan = smoothstep(front, 0.45 - 0.35 * hunger, 0.6 - 0.3 * hunger)
    c = fan * (0.55 + 0.45 * smoothstep(d3, 0.0, 0.06))
    return max(max(a, 0.62 * b), 0.8 * c), c
f    = slime()
wood = aniso_noise(scale=(5, 90), octaves=5, gain=0.72, seed=4381)
cr   = scratches(count=90, length=(0.1, 0.4), width=0.006, angle=0, angle_spread=8, rough=0.8, seed=4382)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, cracks=0.4, seed=4383)
gran = fbm(freq=80, octaves=4, gain=0.8, seed=4384)
log  = mix("#33281e", "#6b543c", wood) * (0.5 + 0.8 * d.tone) * (1 - 0.6 * cr)
col  = mix(mix("#c99a14", "#edd03c", f.h), "#f0e27a", f.h.smoothstep(0.75, 1) * 0.5) * (0.8 + 0.25 * gran)
on   = f.h.smoothstep(0.08, 0.3)
film = f.h.smoothstep(0.0, 0.08) * 0.5
material(relief=0.035 * (0.5 + depth), tile_size=0.15, base=surface(albedo=mix(mix(log, "#a08a3c", film), col, on), roughness=mix(0.9, 0.24, on), height=0.25 * wood - 0.2 * cr + 0.7 * f.h + 0.04 * gran * on + 0.05 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
