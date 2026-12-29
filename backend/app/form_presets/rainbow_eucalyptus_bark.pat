# Rainbow eucalyptus bark, 90 cm across: smooth trunk streaked from top to bottom in lime, teal, orange, maroon and violet where strips have peeled

colour = 0.7       # strength of the colours
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=501) - 0.5, 0)
def run(across, seed):
    return warp(aniso_noise(scale=(across, 2), octaves=5, gain=0.55, seed=seed), by=flow, amount=0.14)
n1, n2, n3, n4 = run(7, 502), run(11, 503), run(9, 504), run(16, 505)
line = run(120, 506)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=507)
def cut(n, at):
    return n.smoothstep(at, at + 0.035)
m1, m2, m3, m4 = cut(n1, 0.52), cut(n2, 0.56), cut(n3, 0.6), cut(n4, 0.62)
c0   = mix("#7f9d58", mix("#8fae3f", "#b9cd62", line), colour)
c1   = mix("#6f9284", mix("#2f7f78", "#5aa892", line), colour)
c2   = mix("#b08a6a", mix("#c8622c", "#e39a4d", line), colour)
c3   = mix("#7a6a72", mix("#6b3350", "#8f5a86", line), colour)
c4   = mix("#8a7060", "#a4664a", line)
col  = mix(mix(mix(mix(c0, c1, m1), c2, m2), c3, m3), c4, m4) * (0.7 + 0.45 * d.tone + 0.15 * line)
rim  = max(max(m1 * (1 - m1), m2 * (1 - m2)), max(m3 * (1 - m3), m4 * (1 - m4))) * 4
h    = 0.7 - 0.12 * m1 + 0.12 * m2 - 0.14 * m3 + 0.2 * m4 + 0.08 * line + 0.06 * rim
material(relief=0.012 * (0.5 + depth), tile_size=0.9, base=surface(albedo=mix(col, "#4c3a2c", rim * 0.35), roughness=0.48 + 0.12 * line + 0.1 * d.tone, height=h + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
