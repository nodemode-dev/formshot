# Okapi haunch, 50 cm across: uneven white bars across velvety dark chocolate, purple-brown sheen
bars = 0.5         # width of the white bars
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=411) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=412) - 0.5))
hair = warp(aniso_noise(scale=(256, 22), octaves=3, gain=0.75, seed=413), by=flow, amount=0.04)
tuft = warp(aniso_noise(scale=(51, 14), octaves=3, gain=0.6, seed=414), by=flow, amount=0.04)

rag  = fbm(freq=12, octaves=4, gain=0.6, seed=415)
@pixel(units=1, out="bar")
def rungs(x, y):
    v = y * 7 + 0.55 * noise(x, y, 0.5, 0.4, 416) + 0.1 * noise(x, y, 0.08, 0.1, 417)
    j = floor(v) % 7
    f = abs(v - floor(v) - 0.5) * 2
    reach = smoothstep(noise(x, y + 3 * j, 0.5, 0.2, 418 + j), -0.55, 0.25)
    w = (0.22 + 0.5 * bars) * (0.55 + 0.6 * rnd(j, 1, 419)) * reach
    return smoothstep(f, w + 0.05, w - 0.05) * (reach > 0.05)
bar  = warp(rungs(), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.02)
choc = mix("#3a2420", "#6b4335", 0.5 * hair + 0.35 * tuft + 0.2 * rag)
sheen = fbm(freq=3, octaves=4, gain=0.5, seed=420)
choc = mix(choc, "#6d4a52", sheen.smoothstep(0.45, 0.75) * 0.4)
col  = mix(choc, mix("#cfc3b0", "#efe8da", hair), bar)
material(relief=0.006, tile_size=0.5, base=surface(albedo=col, roughness=0.5 + 0.22 * hair, height=0.5 * hair + 0.35 * tuft + 0.05 * bar))
