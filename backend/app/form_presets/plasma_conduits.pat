# Plasma conduits, 1.2 m across: glass tubes side by side full of twisting violet lightning, clamped by dark metal collars, copper end rings
power = 0.6        # brightness of the plasma
@pixel(units=6, out="z a col_ gl cop")
def tubes(x, y):
    x = x + 0.5
    i = floor(x)
    f = (x - i - 0.5) / 0.43
    k = i % 6
    z = 0.08
    if abs(f) < 1:
        z = 0.2 + 0.5 * sqrt(1 - f * f)
    yy = y + 0.8 + 1.5 * (k % 2)
    t = yy / 3 - floor(yy / 3)
    d = abs(t - 0.5) * 3
    co, cp = 0, 0
    if d < 0.36 and abs(f) < 1.13:
        co = 1
        z = 0.34 + 0.5 * sqrt(max(1 - (f / 1.15) ** 2, 0)) - 0.09 * smoothstep(abs(d - 0.18), 0.05, 0.02)
        if d > 0.27:
            cp, co = 1, 0
            z -= 0.05
    v = 9
    for m in range(3):
        s = 0.45 * sin(y * 1.0472 * (2 + m) + 2.1 * m + k) + 0.4 * noise(x, y, 9, 0.7, 1471 + m + 5 * k) + 0.18 * noise(x, y, 9, 0.22, 1491 + m + 5 * k)
        v = min(v, abs(f - s) * (0.6 + 0.5 * m))
    gl = (0.035 / (0.035 + v * v * 1.6)) * (abs(f) < 1) * (1 - max(co, cp))
    return z, clamp(f, -1, 1), co, gl, cp
s    = tubes()
soft = fbm(freq=6, octaves=6, gain=0.6, seed=1511)
fine = fbm(freq=70, octaves=4, gain=0.8, seed=1512)
v    = s.gl.smoothstep(0.08, 0.95)
tube = (1 - s.a.abs()).smoothstep(0, 0.03) * (1 - max(s.col_, s.cop))
gls  = mix("#2f2648", "#6a4fa8", v)
gls  = mix(gls, "#f0e4f4", v.smoothstep(0.7, 1))
met  = max(s.col_, s.cop)
material(relief=0.07, tile_size=1.2, base=surface(albedo=mix(mix(mix("#2a2b30", "#3c3e44", fine), gls, tube), mix(mix("#777c84", "#9ea2a8", fine), "#d2906a", s.cop), met), roughness=mix(mix(0.7, 0.05 + 0.06 * soft, tube), 0.3 + 0.16 * fine, met), height=s.z, metallic=met, emissive=(ramp(v, [(0, "#0a0418"), (0.4, "#5a1fd0"), (0.8, "#c07aff"), (1, "#f8eaff")]) * tube * (0.25 + v) * 3) * power))
