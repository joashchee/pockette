// Pockette's GPU compare load (pockette-gpu compare, docs/GPU-SWITCH.md): a fragment-heavy plasma for kmscube's shadertoy mode.
// Pockette's own, MIT. 24 rounds of sin and cos a pixel, so the fragment shader, not the copy to the screen, sets the frame time.
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = iTime * 0.5;
    vec3 c = vec3(0.0);
    for (int i = 0; i < 24; i++) {
        float fi = float(i);
        p += 0.15 * vec2(sin(p.y * 2.3 + t + fi), cos(p.x * 1.7 - t + fi * 0.5));
        c += 0.5 + 0.5 * cos(vec3(0.0, 2.0, 4.0) + p.x * 1.3 + p.y * 0.7 + fi * 0.2);
    }
    fragColor = vec4(c / 24.0, 1.0);
}
