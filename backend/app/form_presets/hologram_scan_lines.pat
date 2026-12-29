# Hologram, 1 m across: floating relief of a terrain drawn in cyan contour lines, thin scan lines, flicker blocks and a brighter sweep band
power = 0.6        # brightness
f    = warp(fbm(freq=2, octaves=3, gain=0.36, seed=1271).levels(0.2, 0.8), amount=0.05, freq=3, seed=1272)
@pixel(units=1, out="ln g gl")
def holo(x, y):
    j = floor(y * 64)
    gx = 0
    if rnd(floor(y * 24), 1, 1273) > 0.86:
        gx = 0.02 * (rnd(floor(y * 24), 2, 1273) - 0.5)
    t = f(x + gx, y)
    d = abs(t * 18 - round(t * 18)) / 18
    s = hypot(f(x + 0.004 + gx, y) - f(x - 0.004 + gx, y), f(x + gx, y + 0.004) - f(x + gx, y - 0.004)) / 0.008
    ln = smoothstep(d / max(s, 0.15), 0.0032, 0.0012)
    u, v = x * 16, y * 16
    g = max(smoothstep(abs(u - round(u)), 0.035, 0.015), smoothstep(abs(v - round(v)), 0.035, 0.015))
    b = rnd(floor(x * 20), floor(y * 60), 1274) > 0.985
    return ln, g, b + 0
s    = holo()
scan_ = waves(shape="sine", freq=(0, 64), phase=0.1)
sweep = waves(shape="sine", freq=(0, 1), phase=0.4).pow(6)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=1275)
v    = (s.ln * (0.55 + 0.6 * f) + 0.22 * s.g + 0.7 * s.gl) * (0.5 + 0.5 * scan_) + 0.2 * sweep * (0.6 + 0.4 * scan_) + 0.25 * (f - 0.4).clamp()
hue  = mix("#1fb0e0", "#a0f4ff", v.clamp())
material(relief=0.012, tile_size=1.0, base=surface(albedo=mix("#1f3444", hue, v.clamp()), roughness=0.1 + 0.12 * fine, height=0.3 + 0.9 * f + 0.03 * s.ln, emissive=hue * v * power * 3, opacity=(0.55 + 0.45 * v).clamp()))
