#include <flutter/runtime_effect.glsl>

// Automatically populated by Flutter's ImageFilter.shader
uniform vec2 uSize;
uniform sampler2D uTexture;

// Custom uniforms (starting at float index 2)
uniform vec4 uPillRect;     // x, y, width, height of active pill
uniform float uBarRadius;   // outer bar corner radius
uniform float uIsDragging;  // 0.0 idle, 1.0 dragging
uniform float uIsDark;      // 0.0 light, 1.0 dark

out vec4 fragColor;

float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

float smin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 uv = fragCoord / safeSize;

  // Outer bar SDF
  vec2 barHalf = safeSize * 0.5;
  float dBar = sdRoundedBox(fragCoord - barHalf, barHalf, min(uBarRadius, barHalf.y));

  // Active / dragging pill SDF
  vec2 pillCenter = uPillRect.xy + uPillRect.zw * 0.5;
  vec2 pillHalf = max(uPillRect.zw * 0.5, vec2(1.0));
  float pillRadius = pillHalf.y;
  float dPill = sdRoundedBox(fragCoord - pillCenter, pillHalf, pillRadius);

  // Smooth liquid merge between bar and lens pill
  float dGlass = smin(dBar, dPill, 8.0);

  // Compute approximate surface normal for lens refraction
  float eps = 1.5;
  float dx = sdRoundedBox(fragCoord + vec2(eps, 0.0) - pillCenter, pillHalf, pillRadius) -
             sdRoundedBox(fragCoord - vec2(eps, 0.0) - pillCenter, pillHalf, pillRadius);
  float dy = sdRoundedBox(fragCoord + vec2(0.0, eps) - pillCenter, pillHalf, pillRadius) -
             sdRoundedBox(fragCoord - vec2(0.0, eps) - pillCenter, pillHalf, pillRadius);
  vec2 normal = normalize(vec2(dx, dy) + vec2(0.0001));

  // Edge refraction zone (stronger near capsule rim, clearest in center)
  float pillEdge = smoothstep(-18.0, 0.0, dPill) * (1.0 - smoothstep(0.0, 3.0, dPill));
  float barEdge = smoothstep(-14.0, 0.0, dBar) * (1.0 - smoothstep(0.0, 3.0, dBar));
  float lensFactor = clamp(pillEdge * (1.15 + 0.45 * uIsDragging) + barEdge * 0.65, 0.0, 1.5);

  // Chromatic dispersion (R/G/B slightly offset along normal at curved edges)
  vec2 refractBase = normal * lensFactor * (10.0 / safeSize);
  vec2 uvR = clamp(uv - refractBase * 1.18, vec2(0.002), vec2(0.998));
  vec2 uvG = clamp(uv - refractBase * 1.00, vec2(0.002), vec2(0.998));
  vec2 uvB = clamp(uv - refractBase * 0.82, vec2(0.002), vec2(0.998));

  // Subtle 5-tap micro-softening inside glass without muddy blur
  vec2 texel = 1.6 / safeSize;
  vec3 refracted;
  refracted.r = (
    texture(uTexture, uvR).r * 0.52 +
    texture(uTexture, clamp(uvR + vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).r * 0.12 +
    texture(uTexture, clamp(uvR - vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).r * 0.12 +
    texture(uTexture, clamp(uvR + vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).r * 0.12 +
    texture(uTexture, clamp(uvR - vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).r * 0.12
  );
  refracted.g = (
    texture(uTexture, uvG).g * 0.52 +
    texture(uTexture, clamp(uvG + vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).g * 0.12 +
    texture(uTexture, clamp(uvG - vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).g * 0.12 +
    texture(uTexture, clamp(uvG + vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).g * 0.12 +
    texture(uTexture, clamp(uvG - vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).g * 0.12
  );
  refracted.b = (
    texture(uTexture, uvB).b * 0.52 +
    texture(uTexture, clamp(uvB + vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).b * 0.12 +
    texture(uTexture, clamp(uvB - vec2(texel.x, 0.0), vec2(0.002), vec2(0.998))).b * 0.12 +
    texture(uTexture, clamp(uvB + vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).b * 0.12 +
    texture(uTexture, clamp(uvB - vec2(0.0, texel.y), vec2(0.002), vec2(0.998))).b * 0.12
  );

  // Specular rim highlight (iOS 26 crisp glass edge)
  float barRim = smoothstep(2.4, 0.0, abs(dBar));
  float pillRim = smoothstep(2.2, 0.0, abs(dPill));
  float topLight = clamp(0.65 - normal.y * 0.45 - normal.x * 0.25, 0.2, 1.0);
  float rimScale = uIsDark > 0.5 ? 0.38 : 1.0;
  float specular = clamp(barRim * 0.42 + pillRim * (0.48 + 0.22 * uIsDragging), 0.0, 0.75) * topLight * rimScale;

  // Frosted luminous tint + specular rim (light vs pitch black OLED dark)
  vec3 tintTarget = uIsDark > 0.5 ? vec3(0.02, 0.02, 0.03) : vec3(0.98, 0.99, 1.0);
  float tintMix = uIsDark > 0.5 ? 0.66 : 0.24;
  vec3 glassTint = mix(refracted, tintTarget, tintMix);
  vec3 finalRgb = clamp(glassTint + vec3(specular), 0.0, 1.0);

  fragColor = vec4(finalRgb, 1.0);
}
