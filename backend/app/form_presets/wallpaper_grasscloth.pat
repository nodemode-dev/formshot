# Grasscloth wallpaper, 60 cm across: knotted grass strands laid across a paper backing, every strand of another shade, glued seams
rough_ = 0.6   # how uneven the strands lie
aged = 0.3   # darkened by the years
@pixel(units=96, out="up tone gap knot")
def strands(x, y):
    w = y + 0.55 * noise(x, y, 24, 3, 41) + 0.2 * noise(x, y, 7, 2, 42)
    j = floor(w)
    k = j % 96
    f = w - j - 0.5
    wide = 0.3 + 0.24 * rnd(k, 1, 43) + 0.1 * noise(x, k * 1.0, 9, 1, 44)
    at = 96 * rnd(k, 2, 45)
    e = (x - at - 48 * round((x - at) / 48))
    lump = exp(-(e / 0.7) ** 2) * step(rnd(k, 3, 46), 0.4)
    wide += 0.25 * lump
    up = sqrt(max(1 - (f / wide) ** 2, 0))
    part = floor((x - at) / 48) % 2
    return up * (0.8 + 0.4 * rnd(k, 4, 47)) + 0.5 * lump * up, rnd(k, 5 + part, 48), step(up, 0.01), lump
g    = strands()
fib  = aniso_noise(scale=(20, 420), octaves=3, gain=0.85, seed=49)
dust = fbm(freq=110, octaves=4, gain=0.95, seed=50)
age  = fbm(freq=4, octaves=6, gain=0.6, seed=51)
hue  = ramp(g.tone, [(0, "#8f7b4c"), (0.3, "#a8925f"), (0.55, "#b9a674"), (0.8, "#96895a"), (1, "#c9b98a")])
grass = hue * (0.62 + 0.55 * fib + 0.12 * dust) * (1 - 0.3 * g.knot)
back = mix("#b5a27a", "#c9b792", dust)
warpy = waves(shape="sine", freq=(48, 0)).smoothstep(0.93, 0.99) * 0.6
col  = mix(mix(grass, back * 0.8, g.gap), "#d9cba4", warpy * (0.4 + 0.6 * fib))
material(relief=0.0045, tile_size=0.6, base=surface(albedo=col * (1 - 0.35 * aged * age), roughness=0.72 + 0.2 * dust - 0.12 * fib, height=(0.4 + rough_) * 0.7 * g.up + 0.12 * fib + 0.08 * warpy + 0.04 * dust))
