# Jay feather close up, 2 cm across: one vane under the lens, sky blue barbs ruled with black and white bars, hooked together
bars = 7           # dark bars across the vane (4 to 10)
@pixel(units=1, out="height barb hook v side")
def vane(x, y):
    a = x - 0.5
    s = abs(a)
    p = y * 22 + 9 * (0.5 - abs(0.5 - s)) + 0.35 * noise(x, y, 0.3, 0.3, 1161)
    j = floor(p)
    f = p - j - 0.5
    b = sqrt(max(1 - (f / 0.42) ** 2, 0))
    h = 0.5 + 0.5 * sin(300 * s + 2.6 * j + 5 * f)
    return b * (0.8 + 0.2 * rnd(j % 22, a > 0, 1162)), b, h, y, a
v    = vane()
shaft = (0.045 - abs(v.side)).smoothstep(0, 0.02)
u    = v.v * bars
bar  = (0.5 + 0.5 * sin(u * 6.2832 + 9 * abs(v.side)))
blue = ramp(bar, [(0.0, "#22252e"), (0.2, "#24456f"), (0.45, "#3f8fcf"), (0.75, "#8cc9ec"), (1.0, "#e6eff0")])
fine = fbm(freq=100, octaves=4, gain=0.85, seed=1163)
col  = mix(blue * (0.45 + 0.5 * v.barb + 0.2 * v.hook), mix("#6b5a4a", "#a8937a", fine), shaft)
rach = (1 - (v.side / 0.045).pow(2)).clamp().pow(0.5)
material(relief=0.035, tile_size=0.02, base=surface(albedo=col, roughness=0.45 + 0.15 * v.hook, height=0.45 * v.height * (1 - shaft) + 0.09 * v.hook * (1 - shaft) + 0.9 * rach))
