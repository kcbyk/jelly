// JellyDrop — real-time Korean 3D liquid-glass jelly blob.
//
// Coordinate space: p is measured in "canvas heights", centered, y-up.
// For a 4:3 canvas p.x ∈ [-0.6667, 0.6667], p.y ∈ [-0.5, 0.5].
//
// Output is PREMULTIPLIED alpha (Flutter convention). Every pixel outside the
// SDF boundary writes exactly vec4(0.0) so the exported PNG is truly
// transparent with no halos, shadows or background.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;          // logical canvas size (w, h)
uniform float uTime;         // seconds, drives subtle squish wobble
uniform float uSeedPrev;     // previous shape seed (morph source)
uniform float uSeed;         // current shape seed (morph target)
uniform float uMorph;        // 0 → 1 (may overshoot for an elastic squish)
uniform vec4 uColorA;        // gradient start (straight rgba, 0..1)
uniform vec4 uColorB;        // gradient end   (straight rgba, 0..1)
uniform float uGloss;        // 0..1 specular / softbox intensity
uniform float uTranslucency; // 0..1 (1 = most see-through)
uniform float uDroplets;     // 0..4, fractional values grow droplets smoothly
uniform float uPixelScale;   // physical pixels per logical pixel (for AA)
uniform float uWidth;        // 0.70..1.22 horizontal scale
uniform float uHeight;       // 0.72..1.25 vertical scale
uniform float uOrganic;      // 0..1 (0 = clean card, 1 = organic metaball cloud)
uniform float uRoundness;    // 0..1 corner softness & smooth-min blending
uniform float uDepth;        // 0..1 3D pillow dome thickness
uniform float uSplashMode;   // 0..1 morphs into bespoke liquid-splash silhouette
uniform float uDropSize;     // 0.50..1.65 overall droplet scale
uniform float uDropWidth;    // 0.60..1.60 droplet horizontal stretch
uniform float uDropHeight;   // 0.60..1.60 droplet vertical stretch
uniform float uDropSpread;   // 0.65..1.45 distance from main body
uniform float uDropFluid;    // 0..1 (0 = crisp bubbles, 1 = gooey fluid drops)

out vec4 fragColor;

const float TAU = 6.28318530718;
const vec2 HALF = vec2(0.66667, 0.5);   // half extents of the 4:3 canvas
const float SAFE = 0.014;               // keep-out margin from canvas edges

// ---------------------------------------------------------------- helpers ---

float hash11(float n) {
  return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

// Polynomial smooth minimum (IQ).
float smin(float a, float b, float k) {
  float kk = max(k, 0.001);
  float h = clamp(0.5 + 0.5 * (b - a) / kk, 0.0, 1.0);
  return mix(b, a, h) - kk * h * (1.0 - h);
}

float smax(float a, float b, float k) {
  return -smin(-a, -b, k);
}

// Smooth rotated oval / liquid pebble (zero straight capsule edges).
float sdOval(vec2 p, vec2 c, vec2 r, float angle) {
  vec2 q = p - c;
  float cs = cos(angle), sn = sin(angle);
  q = vec2(cs * q.x + sn * q.y, -sn * q.x + cs * q.y);
  vec2 k0 = q / r;
  vec2 k1 = q / (r * r);
  float l0 = length(k0);
  float l1 = length(k1);
  return l0 * (l0 - 1.0) / max(l1, 1e-4);
}

// Smooth tapered organic water droplet / bean from two unequal metaballs.
float sdOrganicDrop(vec2 p, vec2 a, float ra, vec2 b, float rb, float k) {
  return smin(length(p - a) - ra, length(p - b) - rb, k);
}

float sdRoundBox(vec2 p, vec2 b, float r) {
  float rr = min(r, min(b.x, b.y) * 0.96);
  vec2 q = abs(p) - b + rr;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rr;
}

// ------------------------------------------------------- shape generation ---

// Core pillow (x, y = half extents, z = corner radius). Scaled by uWidth / uHeight
// and clamped inside safe 4:3 bounds so the silhouette never clips.
vec3 coreFor(float s) {
  float org = clamp(uOrganic, 0.0, 1.0);
  float rnd = clamp(uRoundness, 0.0, 1.0);
  float w = (0.440 + 0.030 * hash11(s * 0.917 + 1.3) * org) * clamp(uWidth, 0.65, 1.25);
  float h = (0.288 + 0.024 * hash11(s * 1.733 + 4.1) * org) * clamp(uHeight, 0.65, 1.28);
  w = min(w, HALF.x - 0.06);
  h = min(h, HALF.y - 0.05);
  float baseR = mix(0.045, min(w, h) * 0.85, rnd);
  float r = baseR + 0.020 * hash11(s * 2.291 + 7.7) * org;
  return vec3(w, h, r);
}

// Metaball lobe i (xy = center, z = radius) for seed s.
vec3 lobeFor(float s, float i) {
  float a = (i + 0.5) / 6.0 * TAU + (hash11(s + i * 7.13) - 0.5) * 0.85;
  float rr = 0.85 + 0.27 * hash11(s * 1.37 + i * 3.71);
  vec2 sc = vec2(clamp(uWidth, 0.65, 1.25), clamp(uHeight, 0.65, 1.28));
  vec2 c = vec2(cos(a) * 0.370, sin(a) * 0.220) * rr * sc;
  float r = (0.080 + 0.050 * hash11(s * 2.11 + i * 5.29)) * sqrt(sc.x * sc.y);
  // Keep lobes inside canvas bounds
  vec2 lim = HALF - vec2(r + SAFE + 0.01);
  c = clamp(c, -lim, lim);
  return vec3(c, r);
}

vec3 lobe(float i) {
  float org = clamp(uOrganic, 0.0, 1.0);
  vec3 l = mix(lobeFor(uSeedPrev, i), lobeFor(uSeed, i), uMorph);
  // Gentle breathing squish scaled by organicness.
  float wobble = mix(0.0015, 0.0065, org);
  l.xy += wobble * vec2(sin(uTime * 1.31 + i * 1.9), cos(uTime * 1.07 + i * 2.7));
  l.z *= (1.0 + 0.025 * org * sin(uTime * 1.6 + i * 1.3));
  return l;
}

float sdMain(vec2 p, vec3 core, vec3 l0, vec3 l1, vec3 l2, vec3 l3, vec3 l4, vec3 l5) {
  float org = clamp(uOrganic, 0.0, 1.0);
  float rnd = clamp(uRoundness, 0.0, 1.0);
  float dBox = sdRoundBox(p, core.xy, core.z);
  if (org < 0.005) {
    return dBox;
  }
  float k = mix(0.045, 0.115, rnd);
  float d = dBox;
  d = smin(d, length(p - l0.xy) - l0.z * org, k);
  d = smin(d, length(p - l1.xy) - l1.z * org, k);
  d = smin(d, length(p - l2.xy) - l2.z * org, k);
  d = smin(d, length(p - l3.xy) - l3.z * org, k);
  d = smin(d, length(p - l4.xy) - l4.z * org, k);
  d = smin(d, length(p - l5.xy) - l5.z * org, k);
  return mix(dBox, d, smoothstep(0.0, 0.25, org));
}

// Droplet seed placement (xy = start position, z = radius). Supports up to 6 droplets.
vec3 dropletFor(float s, float i) {
  float base = hash11(s * 0.713 + 9.1) * TAU;
  float a = base + i * (TAU / 6.0) + (hash11(s + i * 9.31) - 0.5) * 0.65;
  float r = (0.028 + 0.020 * hash11(s * 3.17 + i * 2.13)) * clamp(uDropSize, 0.5, 1.65);
  return vec3(cos(a) * 0.585, sin(a) * 0.425, r);
}

// Push a droplet outward until it floats off the main blob at uDropSpread distance,
// then clamp it inside the 4:3 safe bounds so it is never cropped.
// Skips all work immediately when inactive (big GPU win for 120fps on low-end GPUs).
vec3 droplet(float i, vec3 core, vec3 l0, vec3 l1, vec3 l2, vec3 l3, vec3 l4, vec3 l5) {
  float act = clamp(uDroplets - i, 0.0, 1.0);
  if (act <= 0.002) {
    return vec3(0.0, 0.0, 0.0);
  }
  act = act * act * (3.0 - 2.0 * act);
  vec3 dr = mix(dropletFor(uSeedPrev, i), dropletFor(uSeed, i), uMorph);
  vec2 c = dr.xy;
  float r = dr.z;
  float gap = mix(0.012, 0.072, clamp((uDropSpread - 0.65) / 0.80, 0.0, 1.0));
  for (int k = 0; k < 2; k++) {
    float dm = sdMain(c, core, l0, l1, l2, l3, l4, l5);
    vec2 dir = normalize(c + vec2(1e-4, 0.0));
    c += dir * max(r + gap - dm, 0.0);
  }
  vec2 dropR = vec2(r * clamp(uDropWidth, 0.6, 1.6), r * clamp(uDropHeight, 0.6, 1.6));
  vec2 lim = HALF - dropR - vec2(SAFE);
  c = clamp(c, -lim, lim);
  float driftAmp = mix(0.004, 0.009, clamp(uDropFluid, 0.0, 1.0));
  c += driftAmp * vec2(sin(uTime * 0.9 + i * 2.3), cos(uTime * 1.1 + i * 1.7));
  return vec3(c, r * act);
}

// Evaluate a single sculpted droplet (bubble at fluid=0 → tapered liquid drop at fluid=1).
float evalDrop(vec2 p, vec3 d, float idx) {
  if (d.z <= 0.002) return 1e3;
  float fluid = clamp(uDropFluid, 0.0, 1.0);
  float dw = clamp(uDropWidth, 0.6, 1.6);
  float dh = clamp(uDropHeight, 0.6, 1.6);
  vec2 radii = vec2(d.z * dw, d.z * dh);
  float angle = (idx * 0.75 - 1.2) * fluid;
  float dOval = sdOval(p, d.xy, radii, angle);
  if (fluid < 0.02) return dOval;
  // Add a smaller tapered tail pointing toward the centre for fluid/organic feel.
  vec2 toCenter = normalize(-d.xy + vec2(1e-4, 0.0));
  vec2 tailPos = d.xy + toCenter * (d.z * 0.85 * fluid);
  float dTail = length((p - tailPos) / vec2(dw, dh)) - d.z * 0.56;
  float dFluid = smin(dOval, dTail * min(dw, dh), d.z * 0.95);
  return mix(dOval, dFluid, fluid);
}

// Bespoke "Sıvı" (Liquid Splash) silhouette: wide pinched-waist body + up to 6 organic droplets.
float sdSplashMain(vec2 p) {
  vec2 sc = vec2(clamp(uWidth, 0.70, 1.22), clamp(uHeight, 0.72, 1.25));
  vec2 q = p / sc;
  q += 0.003 * vec2(sin(uTime * 1.1 + q.y * 5.0), cos(uTime * 0.95 + q.x * 4.5));

  float d = length(q - vec2(-0.31, 0.08)) - 0.195;
  d = smin(d, length(q - vec2(-0.35, -0.11)) - 0.175, 0.13);
  d = smin(d, length(q - vec2(-0.08, -0.03)) - 0.205, 0.14);
  d = smin(d, length(q - vec2(0.06, -0.14)) - 0.165, 0.13);
  d = smin(d, length(q - vec2(0.32, 0.08)) - 0.175, 0.15);
  d = smin(d, length(q - vec2(0.30, -0.12)) - 0.165, 0.14);
  d = smin(d, sdRoundBox(q - vec2(0.0, -0.02), vec2(0.32, 0.14), 0.11), 0.12);

  // Silky smooth inward waists (top-center dip, right-side pinch, left-side pinch)
  d = smax(d, -(length(q - vec2(0.04, 0.31)) - 0.150), 0.12);
  d = smax(d, -(length(q - vec2(0.57, -0.02)) - 0.120), 0.10);
  d = smax(d, -(length(q - vec2(-0.57, -0.02)) - 0.100), 0.09);

  return d * min(sc.x, sc.y);
}

vec2 evalSplashDrop(vec2 q, vec2 basePos, vec2 baseRad, float ang, float idx, float driftSign,
                    vec2 sc, float sz, float dw, float dh, float sp, float fl, vec2 drift) {
  float act = clamp(uDroplets - idx, 0.0, 1.0);
  act = act * act * (3.0 - 2.0 * act);
  if (act <= 0.005) return vec2(1e3, 0.045);

  vec2 c = basePos * mix(0.86, 1.16, (sp - 0.65) / 0.80) + drift * driftSign;
  float avgR = (baseRad.x + baseRad.y) * 0.5;
  vec2 rShape = mix(vec2(avgR), baseRad, 0.35 + 0.65 * fl) * vec2(dw, dh) * sz * act;
  vec2 lim = (HALF / sc) - rShape - vec2(SAFE);
  c = clamp(c, -lim, lim);

  float t = sdOval(q, c, rShape, ang * (0.25 + 0.75 * fl));
  if (fl > 0.15) {
    vec2 dir = normalize(-c + vec2(1e-4, 0.0));
    vec2 tailC = c + dir * (avgR * sz * act * 0.55 * fl);
    float tTail = sdOval(q, tailC, rShape * 0.62, ang);
    t = smin(t, tTail, avgR * sz * act * 0.75 * fl);
  }
  return vec2(t, max(rShape.x, rShape.y));
}

vec2 sdSplashDroplets(vec2 p) {
  vec2 sc = vec2(clamp(uWidth, 0.70, 1.22), clamp(uHeight, 0.72, 1.25));
  vec2 q = p / sc;
  float sz = clamp(uDropSize, 0.5, 1.65);
  float dw = clamp(uDropWidth, 0.6, 1.6);
  float dh = clamp(uDropHeight, 0.6, 1.6);
  float sp = clamp(uDropSpread, 0.65, 1.45);
  float fl = clamp(uDropFluid, 0.0, 1.0);
  vec2 drift = mix(0.0025, 0.006, fl) * vec2(sin(uTime * 0.9), cos(uTime * 1.1));

  float dd = 1e3;
  float rd = 0.045;
  vec2 res;

  res = evalSplashDrop(q, vec2(-0.225, 0.330), vec2(0.072, 0.042), -0.45, 0.0, 1.0, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }
  res = evalSplashDrop(q, vec2(0.310, 0.335), vec2(0.056, 0.036), 0.06, 1.0, -0.8, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }
  res = evalSplashDrop(q, vec2(-0.545, -0.025), vec2(0.036, 0.048), 0.10, 2.0, 1.0, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }
  res = evalSplashDrop(q, vec2(-0.265, -0.360), vec2(0.064, 0.039), -0.18, 3.0, -0.8, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }
  res = evalSplashDrop(q, vec2(0.320, -0.348), vec2(0.060, 0.038), -0.05, 4.0, 1.0, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }
  res = evalSplashDrop(q, vec2(0.540, 0.020), vec2(0.034, 0.044), -0.12, 5.0, -0.8, sc, sz, dw, dh, sp, fl, drift);
  if (res.x < dd) { dd = res.x; rd = res.y; }

  return vec2(dd * min(sc.x, sc.y), rd * min(sc.x, sc.y));
}

// Returns (signed distance, local pillow depth R).
vec2 scene(vec2 p, vec3 core, vec3 l0, vec3 l1, vec3 l2, vec3 l3, vec3 l4, vec3 l5,
           vec3 d0, vec3 d1, vec3 d2, vec3 d3, vec3 d4, vec3 d5) {
  float sm = clamp(uSplashMode, 0.0, 1.0);
  float mainR = mix(0.055, 0.195, clamp(uDepth, 0.0, 1.0));
  float fluidK = mix(0.004, 0.055, clamp(uDropFluid, 0.0, 1.0));

  // Fast path: pure splash mode skips normal metaball evaluation completely.
  if (sm > 0.999) {
    float dsm = sdSplashMain(p);
    if (uDroplets <= 0.005) return vec2(dsm, mainR);
    vec2 dsd = sdSplashDroplets(p);
    float dSplash = smin(dsm, dsd.x, fluidK);
    float rSplash = (dsd.x < dsm) ? max(dsd.y, 0.004) : mainR;
    return vec2(dSplash, rSplash);
  }

  float dm = sdMain(p, core, l0, l1, l2, l3, l4, l5);
  float dNormal = dm;
  float rNormal = mainR;
  if (uDroplets > 0.005) {
    float dd = 1e3;
    float rd = 0.05;
    float t;
    t = evalDrop(p, d0, 0.0); if (t < dd) { dd = t; rd = d0.z; }
    t = evalDrop(p, d1, 1.0); if (t < dd) { dd = t; rd = d1.z; }
    t = evalDrop(p, d2, 2.0); if (t < dd) { dd = t; rd = d2.z; }
    t = evalDrop(p, d3, 3.0); if (t < dd) { dd = t; rd = d3.z; }
    t = evalDrop(p, d4, 4.0); if (t < dd) { dd = t; rd = d4.z; }
    t = evalDrop(p, d5, 5.0); if (t < dd) { dd = t; rd = d5.z; }
    dNormal = smin(dm, dd, fluidK);
    rNormal = (dd < dm) ? max(rd, 0.004) : mainR;
  }

  if (sm < 0.001) {
    return vec2(dNormal, rNormal);
  }
  float dsm = sdSplashMain(p);
  vec2 dsd = (uDroplets > 0.005) ? sdSplashDroplets(p) : vec2(1e3, 0.045);
  float dSplash = smin(dsm, dsd.x, fluidK);
  float rSplash = (dsd.x < dsm) ? max(dsd.y, 0.004) : mainR;
  return vec2(mix(dNormal, dSplash, sm), mix(rNormal, rSplash, sm));
}

// ------------------------------------------------------------------ main ---

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uSize.y;
  p.y = -p.y;

  // Hard outside-canvas guard.
  if (abs(p.x) > HALF.x || abs(p.y) > HALF.y) {
    fragColor = vec4(0.0);
    return;
  }

  // Fast path: skip normal core/lobe/droplet setup completely when in pure splash mode.
  vec3 core = vec3(0.0);
  vec3 l0 = vec3(0.0), l1 = vec3(0.0), l2 = vec3(0.0), l3 = vec3(0.0), l4 = vec3(0.0), l5 = vec3(0.0);
  vec3 d0 = vec3(0.0), d1 = vec3(0.0), d2 = vec3(0.0), d3 = vec3(0.0), d4 = vec3(0.0), d5 = vec3(0.0);
  if (uSplashMode < 0.999) {
    core = mix(coreFor(uSeedPrev), coreFor(uSeed), uMorph);
    l0 = lobe(0.0);
    l1 = lobe(1.0);
    l2 = lobe(2.0);
    l3 = lobe(3.0);
    l4 = lobe(4.0);
    l5 = lobe(5.0);
    if (uDroplets > 0.005) {
      d0 = droplet(0.0, core, l0, l1, l2, l3, l4, l5);
      d1 = droplet(1.0, core, l0, l1, l2, l3, l4, l5);
      d2 = droplet(2.0, core, l0, l1, l2, l3, l4, l5);
      d3 = droplet(3.0, core, l0, l1, l2, l3, l4, l5);
      d4 = droplet(4.0, core, l0, l1, l2, l3, l4, l5);
      d5 = droplet(5.0, core, l0, l1, l2, l3, l4, l5);
    }
  }

  vec2 s = scene(p, core, l0, l1, l2, l3, l4, l5, d0, d1, d2, d3, d4, d5);
  float d = s.x;
  float R = s.y;

  // ~1.25 physical pixels of analytic anti-aliasing at any export scale.
  float aa = 1.25 / (uSize.y * max(uPixelScale, 0.5));
  if (d > aa) {
    fragColor = vec4(0.0);   // TRUE transparency outside the jelly
    return;
  }
  float coverage = 1.0 - smoothstep(-aa, aa, d);

  // Analytical-style normal from the SDF gradient (forward differences).
  float e = 0.0015;
  float dx = scene(p + vec2(e, 0.0), core, l0, l1, l2, l3, l4, l5, d0, d1, d2, d3, d4, d5).x - d;
  float dy = scene(p + vec2(0.0, e), core, l0, l1, l2, l3, l4, l5, d0, d1, d2, d3, d4, d5).x - d;
  vec2 g = vec2(dx, dy);
  float gl = length(g);
  g = gl > 1e-6 ? g / gl : vec2(0.0, 1.0);

  // Pillow height profile: circular rim of radius R, flat-ish plateau inside.
  float u = 1.0 - clamp(-d / R, 0.0, 1.0);     // 1 at edge, 0 deep inside
  float h = sqrt(max(1.0 - u * u, 0.0));
  vec3 n = normalize(vec3(g * (u / max(h, 0.06)), 1.0));
  vec2 dirN = normalize(n.xy + vec2(1e-5));

  // ------------------------------------------------------- color body ---
  vec3 cA = uColorA.rgb;
  vec3 cB = uColorB.rgb;
  float t = dot(p, normalize(vec2(1.0, -0.62))) / 1.05 + 0.5;
  // Internal liquid colour bleeding + refraction bend near the rim.
  t += 0.075 * sin(p.x * 5.2 + uSeed * 1.7 + uTime * 0.45) * cos(p.y * 6.3 - uTime * 0.33);
  t -= dot(n.xy, vec2(1.0, -0.62)) * 0.14;
  t = smoothstep(0.0, 1.0, clamp(t, 0.0, 1.0));
  vec3 base = mix(cA, cB, t);
  vec3 bleed = mix(cB, cA, t);

  vec3 col = base;

  // Liquid depth: darker, more saturated band along the inner rim.
  float innerDark = smoothstep(0.30, 0.82, u) * (1.0 - smoothstep(0.86, 1.0, u));
  col = mix(col, pow(col, vec3(1.65)) * 0.92, innerDark * 0.55);

  // Luminous translucent centre with a hint of the opposite hue bleeding in.
  float centre = (1.0 - u) * (1.0 - u);
  col = mix(col, col + bleed * 0.18, centre * 0.6);
  col += 0.06 * centre;

  // Diffuse wrap from the top-left softbox.
  vec3 L = normalize(vec3(-0.55, 0.68, 0.72));
  col *= 0.80 + 0.26 * max(dot(n, L), 0.0);

  // Fresnel rim lighting: bright glossy edge, clear centre.
  float F = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.4);
  vec3 rimCol = mix(base, vec3(1.0), 0.62);
  col = mix(col, rimCol, F * 0.78);

  // Caustic: light focused through the jelly lands on the far (bottom-right) rim.
  float caustic = smoothstep(0.15, 0.95, dot(dirN, normalize(vec2(0.72, -0.69)))) *
                  smoothstep(0.35, 0.75, u) * (1.0 - smoothstep(0.8, 0.96, u));
  col += mix(base, vec3(1.0), 0.4) * caustic * 0.22;

  // ---------------------------------------------------------- specular ---
  float gloss = clamp(uGloss, 0.0, 1.0);

  // Primary softbox: crisp curved white reflection hugging the top-left rim.
  float band1 = smoothstep(0.44, 0.58, u) * (1.0 - smoothstep(0.76, 0.86, u));
  float arc1 = smoothstep(0.50, 0.86, dot(dirN, normalize(vec2(-0.62, 0.78))));
  float soft1 = band1 * arc1;

  // Secondary bounce: softer, wider highlight bottom-right.
  float band2 = smoothstep(0.52, 0.74, u) * (1.0 - smoothstep(0.86, 0.98, u));
  float arc2 = smoothstep(0.55, 0.95, dot(dirN, normalize(vec2(0.70, -0.71))));
  float soft2 = band2 * arc2;

  // Point sparkle (Blinn-Phong).
  vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
  float spec = pow(max(dot(n, H), 0.0), mix(24.0, 110.0, gloss));

  float hl = gloss * (soft1 * 0.95 + soft2 * 0.42 + spec * 0.85);
  col = mix(col, vec3(1.0), clamp(hl, 0.0, 1.0));

  // ------------------------------------------------------------- alpha ---
  // Interior 0.72–0.92 depending on translucency, thicker at Fresnel rim.
  float aCentre = mix(0.92, 0.72, clamp(uTranslucency, 0.0, 1.0));
  float alpha = mix(aCentre, 0.97, F);
  alpha = clamp(alpha + hl * 0.55, 0.0, 1.0) * coverage;

  col = clamp(col, 0.0, 1.0);
  fragColor = vec4(col * alpha, alpha);   // premultiplied
}
