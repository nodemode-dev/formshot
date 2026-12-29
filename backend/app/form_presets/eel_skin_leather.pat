# Eel skin leather, 30 cm across: narrow glossy strips sewn side by side, a dark line down each back and hair-fine pleats across, burgundy
gloss = 0.7        # gloss
@pixel(units=7, out="pad spine seam id thread")
def strips(x, y):
    i = floor(x)
    a = x - i - 0.5
    m = a + 0.05 * noise(x, y, 1, 2.2, 2771)
    v = y * 7
    t = abs(v - floor(v) - 0.5)
    th = smoothstep(abs(abs(a) - 0.43), 0.02, 0.008) * smoothstep(t, 0.33, 0.27)
    return sqrt(max(1 - (a / 0.52) ** 4, 0)), smoothstep(abs(m), 0.05, 0.015), smoothstep(abs(a), 0.47, 0.5), 1 + i % 7, th
s    = strips()
r    = tile_random(s.id, seed=2775).value
flow = vec2(0 * r, fbm(freq=4, octaves=3, gain=0.5, seed=2776) - 0.5)
ple  = warp(aniso_noise(scale=(20, 200), octaves=3, gain=0.7, seed=2777), by=flow, amount=0.08)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2778)
fine = fbm(freq=110, octaves=4, gain=0.8, seed=2779)
col  = mix("#5a1a26", "#a13a48", 0.4 * ple + 0.3 * soft + 0.3 * r)
col  = mix(col, "#2c1218", s.spine * 0.75 + 0.7 * s.seam)
col  = mix(col, "#c98a86", s.thread * 0.8) * (0.88 + 0.2 * fine)
material(relief=0.012, tile_size=0.3, base=surface(albedo=col, roughness=(0.55 - 0.42 * gloss + 0.22 * ple).clamp(0.08, 1), height=0.7 * s.pad + 0.12 * ple - 0.12 * s.spine - 0.3 * s.seam + 0.1 * s.thread))
