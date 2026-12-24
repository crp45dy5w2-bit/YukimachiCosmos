enum Shader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    struct U { float4 cam, misc, back, size; };
    struct I { float4 place, color, a, b, c; };
    static float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float hash3(float3 p) { p = fract(p * float3(.1031, .1130, .0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
    static float noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f);
        return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y); }
    static float fbm(float2 p) { float s = 0, a = .5; for (int i = 0; i < 5; i++) { s += a * noise(p); p = float2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + 17.1; a *= .5; } return s; }
    static float noise3(float3 p) { float3 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f); float2 e = float2(0, 1);
        return mix(mix(mix(hash3(i), hash3(i + e.yxx), f.x), mix(hash3(i + e.xyx), hash3(i + e.yyx), f.x), f.y),
                   mix(mix(hash3(i + e.xxy), hash3(i + e.yxy), f.x), mix(hash3(i + e.xyy), hash3(i + e.yyy), f.x), f.y), f.z); }
    static float fbm3(float3 p, int n) { float s = 0, a = .5; for (int i = 0; i < n; i++) { s += a * noise3(p); p = p * 2.03 + 11.7; a *= .5; } return s; }

    // 熱さの色。0 で暗い赤、1 で青白
    static float3 ember(float h) { h = saturate(h);
        return float3(smoothstep(-.12, .40, h), pow(smoothstep(.08, .95, h), 1.5) * .88, pow(smoothstep(.40, 1.05, h), 1.3) * 1.15) * (.16 + 1.0 * h); }
    static float3 field(float2 w, float cell, float rare, float t) {
        float2 g = floor(w / cell), f = fract(w / cell) - .5; float h = hash(g + 3.7);
        if (h < rare) return 0;
        float2 o = (float2(hash(g + 11.3), hash(g + 27.9)) - .5) * .7; float d = length(f - o) * cell, m = hash(g + 5.1);
        float3 c = mix(float3(1, .72, .52), float3(.66, .80, 1), hash(g + 8.8));
        return c * (.25 + m * m * 1.3) * exp(-d * d / (.35 + m * .9)) * (.85 + .15 * sin(t * (1 + m * 2) + m * 40)); }
    static float3 sky(float2 w, float t) { return field(w, 26, .72, t) * .55 + field(w + 91, 71, .55, t) * .9; }

    struct F { float4 pos [[position]]; float2 uv; };
    vertex F full(uint i [[vertex_id]]) { float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1); return { float4(p, 0, 1), p }; }
    fragment float4 backFrag(F in [[stage_in]], constant U &u [[buffer(0)]], texture2d<float> map [[texture(0)]]) {
        float2 w = u.cam.xy + in.uv / u.cam.zw, q = (w - float2(600, 380)) / 380; float t = u.misc.x, r = length(q), p = u.back.y; int era = int(u.misc.z + .5);
        float3 c = 0;
        if (era == 0) {
            float s = u.back.x, R = s * 1.75, k = r / max(.001, R);
            float2 e = q / max(.02, s); float a = fbm(e * 1.5 + t * .10), b = fbm(e * 3.4 - t * .16 + a * 2.4), heat = 1.08 * exp(-max(0., s - .1) * .42);
            float edge = smoothstep(1.05, .35, k + (b - .5) * .55), fil = pow(saturate(1 - abs(b - .5) * 5), 3.);
            c = ember(heat * (.62 + .75 * (b - .25)) + .15 * (1 - k)) * edge * (.40 + .75 * heat) * (.45 + 1.1 * b) + ember(heat + .12) * fil * edge * .38;
            c += float3(.8, .9, 1) * exp(-r / max(.012, s * .16)) * (s < .03 ? 2.4 : 1.5 * heat * heat * heat);
            c += float3(.9, .95, 1) * 5 * exp(-pow((s - .16) * 11, 2.)) * exp(-r * .8);
        } else if (era == 1) {
            float fog = u.back.x, a = fbm(q * 1.5 + t * .05), b = fbm(q * 3.2 - t * .07 + a * 2);
            c = ember(.50 - .26 * min(1., p / .55) + (b - .5) * .35) * fog * (.10 + .42 * b * b * 1.6);
            c += float3(.010, .013, .030) * (1 - fog) * (.4 + a * 1.4);
        } else if (era == 2) {
            float a = fbm(q * 1.2 + 4), b = fbm(q * 2.6 + a * 2 + t * .006), web = pow(saturate(1 - abs(b - .5) * 4.5), 3.);
            c = float3(.030, .026, .075) * a + float3(.05, .04, .15) * web * a + float3(.05, .02, .06) * b * b;
        } else if (era == 3) {
            float a = fbm(q * 1.1 + float2(t * .006, 2)), b = fbm(q * 2.4 + a * 2.6 - t * .008), lane = smoothstep(.42, .62, b);
            c = mix(float3(.012, .030, .042), float3(.075, .050, .038), a) * (.35 + 1.3 * b) * (1 - lane * .72);
            c += sky(w, t) * (1 - lane) * .35; c += float3(.32, .17, .08) * u.back.x * exp(-r * r * 1.6) * (.4 + b);
        } else if (era == 4) {
            float2 d = float2(q.x, q.y / .36); float k = length(d), an = atan2(d.y, d.x), ring = fbm(float2(k * 9, 0) + 1.1 * float2(cos(an + t * .04 / max(.4, k)), sin(an + t * .04 / max(.4, k)))) , disk = exp(-pow(max(0., k - .5) / 1.05, 2.)) * smoothstep(.35, .8, k);
            c = sky(w, t) * .8 + float3(.30, .165, .085) * disk * (.25 + 1.2 * ring) * u.back.x * .8 + float3(.05, .028, .016) * exp(-r * 1.1) * u.back.x;
            c += float3(1, .72, .42) * .16 * exp(-length(q - float2(-2.5, 1.2)) * 1.2);
        } else if (era == 5) {
            c = sky(w, t) * .9 + float3(1, .80, .55) * .20 * exp(-length(q - float2(-2.5, 1.2)) * 1.1);
        } else if (era == 6) {
            c = sky(w, t) + float3(.10, .07, .04) * exp(-r * 2.2) + float3(.012, .016, .034) * fbm(q * 1.3 + 9);
        } else if (era == 7) {
            float red = u.back.x, shed = u.back.z;
            c = sky(w, t) + float3(.30, .09, .03) * exp(-r * 1.3) * red * (1 - shed) + float3(.012, .012, .03) * fbm(q * 1.3 + 9);
            if (shed > 0) {
                float an = atan2(q.y, q.x), wob = fbm(q * 2.2 + 3) * .30 + .06 * sin(an * 2 + .6), R = .10 + shed * .72 + max(0., p - .8) * .55, k = (r + wob - .15) / R;
                float2 ray = float2(cos(an), sin(an)); float fine = .55 * fbm(ray * 5 + r * .9 - t * .02) + .55 * fbm(q * 5.5 + ray * 2), life = smoothstep(0., .15, shed) * (1 - .55 * smoothstep(.84, 1., p));
                float inner = exp(-pow((k - .62) / .26, 2.)), outer = exp(-pow((k - 1.02) / .17, 2.));
                float knot = pow(saturate(fine * 1.55), 2.6); c += (float3(.07, .50, .50) * inner * .62 + float3(.95, .20, .13) * outer * .80 + float3(.20, .28, .80) * exp(-k * k * 5) * .34) * (.10 + 1.5 * knot) * life;
            }
        } else if (era == 8) {
            c = field(w, 90, .93, t) * .3 * max(0., 1 - p * 3) + float3(.011, .010, .020) * fbm(q + 5) * (.25 + u.back.x);
        } else if (era == 12) {
            // 上から見た、夜の近い大地
            constexpr sampler ms(filter::linear, address::mirrored_repeat); float2 v = (w + float2(20)) / float2(1240, 800), e = float2(1.2 / 248, 1.2 / 160);
            float winter = u.size.x, dust = u.size.y, wild = u.size.z, fine = fbm(w * .045);
            float4 m = map.sample(ms, v); float h = m.x + (fine - .48) * .030;
            float hx = map.sample(ms, v + float2(e.x, 0)).x - map.sample(ms, v - float2(e.x, 0)).x + (fbm(w * .045 + float2(.09, 0)) - fine) * .05, hy = map.sample(ms, v + float2(0, e.y)).x - map.sample(ms, v - float2(0, e.y)).x + (fbm(w * .045 + float2(0, .09)) - fine) * .05;
            float shade = clamp(1 + (hx * .8 - hy * .6) * 17, .35, 1.9), land = smoothstep(.497, .503, h), up = saturate((h - .5) * 2.2);
            float3 sea = mix(float3(.004, .012, .036), float3(.014, .058, .092), smoothstep(.22, .50, h)); sea += float3(.02, .07, .09) * exp(-abs(h - .492) * 95) + float3(.010, .016, .024) * pow(noise(w * .11 + float2(t * .25, t * .11)), 3.);
            float tree = saturate(m.y * 1.9 - .45) * smoothstep(.62, .20, up); float3 dirt = mix(float3(.074, .058, .044), float3(.125, .108, .094), up);
            float3 soil = mix(dirt, float3(.022, .068, .034), tree * (.25 + .75 * wild) + .35 * wild * (1 - up) * (1 - tree)); soil = mix(soil, float3(.20, .22, .26), smoothstep(.62, .85, up + fine * .2));
            soil = mix(soil, float3(.24, .27, .33), winter * smoothstep(.22, .62, fine + .25)); soil *= shade;
            float river = smoothstep(.10, .55, m.z) * land; soil = mix(soil, float3(.030, .100, .150), river * .85 * (1 - winter * .6));
            float line = abs(fract(h * 22) - .5); soil += float3(.028, .034, .040) * smoothstep(.10, .0, line) * .5;
            c = mix(sea, soil, land);
            float cl = fbm(w * .0062 + float2(t * .012, t * .004) + fbm(w * .012) * .8); c = mix(c, float3(.070, .080, .105), smoothstep(.56, .82, cl) * .42 * (1 - dust));
            float sm = fbm(w * .008 - float2(t * .03, 0) + fbm(w * .016 + t * .01) * 1.6); c = mix(c, float3(.066, .050, .044) * (.35 + 1.2 * sm), dust * saturate(.45 + sm * .8));
            c *= 1 - .35 * smoothstep(.9, 1.9, r);
        } else if (era == 13) {
            // 海の底の、熱い水のわき出し口
            float2 g = w - float2(600, 40); float a = fbm(q * 1.6 + float2(0, -t * .05)), b = fbm(q * 3.4 + float2(0, -t * .14) + a * 2), up = max(0., g.y);
            c = mix(float3(.004, .018, .034), float3(.008, .050, .072), smoothstep(-1., 1.2, q.y)) * (.5 + 1.0 * a);
            float plume = exp(-pow((g.x + (b - .5) * 90) / (38 + up * .32), 2.)) * exp(-up / 360);
            c += float3(.50, .20, .07) * plume * (.25 + 1.0 * b) * .75 + float3(1, .36, .10) * exp(-length(g * float2(1, 1.3)) / 58) * .8;
            float bed = 46 + 30 * fbm(float2(w.x * .012, 3)) + 74 * exp(-pow(g.x / 62, 2.)) - 34 * exp(-pow(g.x / 17, 2.));
            float3 rock = float3(.030, .026, .030) * (.5 + 1.1 * fbm(w * .05)) + float3(.60, .20, .06) * exp(-abs(g.x) / 60) * .16; c = mix(c, rock, smoothstep(2., -2., w.y - bed));
            float ray = pow(noise(float2(q.x * 3.2 - q.y * .7 + t * .03, 2)), 3.); c += float3(.012, .050, .060) * ray * smoothstep(-.2, 1.1, q.y);
        } else if (era == 14) {
            // 海と陸の断面。地面の形は EvolutionStage.ground とそろえる
            float x = w.x - 600, y = w.y - 380, ox = u.back.x, ice = u.back.z, dust = u.back.w; float s = saturate((x + 250) / 700); s = s * s * (3 - 2 * s);
            float gr = -270 + 350 * s + 13 * sin(x * .021) + 7 * sin(x * .053 + 1), fine = fbm(w * .03);
            float3 low = mix(float3(.30, .145, .07), float3(.13, .20, .30), smoothstep(.1, .7, ox)), top = mix(float3(.085, .040, .040), float3(.016, .040, .105), smoothstep(.1, .7, ox));
            float3 air = mix(low, top, smoothstep(-20., 330., y)); air += sky(w, t) * smoothstep(120., 380., y) * .45 * (1 - dust); float cl = fbm(float2(w.x * .0045 + t * .008, w.y * .012) + fine * .5); air = mix(air, float3(.26, .27, .31) * (.6 + .4 * ox), smoothstep(.52, .80, cl) * smoothstep(20., 160., y) * .40);
            air += float3(1, .70, .40) * .30 * exp(-length(float2(x + 330, y - 250)) / 120) * (1 - dust * .85);
            float depth = -y; float3 water = mix(float3(.030, .150, .185), float3(.004, .026, .060), saturate(depth / 270)); water *= .7 + .5 * noise(float2(x * .02 + y * .012 + t * .15, 4)) * exp(-depth / 160) + .3;
            float surf = 2.5 * sin(x * .05 + t * 1.3) + 1.5 * sin(x * .11 - t * .9); c = mix(water, air, smoothstep(-1.5, 1.5, y - surf)); c += float3(.30, .42, .46) * exp(-abs(y - surf) / 2.2) * .5 * (1 - ice);
            c = mix(c, float3(.50, .60, .70) * (.55 + .6 * fine), ice * smoothstep(3., -3., abs(y + 4) - 10 - 8 * fine));
            float under = gr - y; float3 soil = mix(float3(.105, .082, .058), float3(.030, .024, .026), saturate(under / 130)) * (.55 + .9 * fbm(w * .05 + float2(0, under * .02))); soil = mix(soil, float3(.055, .150, .065), smoothstep(12., 0., under) * smoothstep(.5, .85, ox) * step(0., gr) * (1 - dust * .7)); soil = mix(soil, float3(.42, .48, .55), smoothstep(13., 2., under) * ice * step(0., gr));
            c = mix(c, soil, smoothstep(-1.2, 1.2, under)); c = mix(c, c * float3(.50, .34, .26), dust * .8);
        } else if (era == 11) {
            // 粒のうまれる、熱い海
            float a = fbm(q * 1.7 + t * .09), b = fbm(q * 3.8 - t * .12 + a * 2.2), fil = pow(saturate(1 - abs(b - .5) * 5), 3.);
            c = ember(.66 - .16 * p + (b - .5) * .4) * (.07 + .34 * b * b * 1.6) * (1 - .35 * p) + ember(.72 - .2 * p) * fil * .10 * (1 - p * .7);
        } else if (era == 10) {
            // つぶれていく雲と、中心の光に照らされた円盤
            float cloud = u.back.x, disk = u.back.z, fire = u.back.w; float a = fbm(q * 1.1 + float2(t * .006, 2)), b = fbm(q * (2.1 + p * .8) + a * 2.4 - t * .008), lane = smoothstep(.42, .62, b);
            c = sky(w, t) * (1 - cloud * lane) * (.35 + .55 * (1 - cloud));
            c += mix(float3(.030, .034, .060), float3(.130, .075, .050), a) * (.3 + 1.3 * b) * (1 - lane * .6) * cloud * (.55 + .9 * exp(-r * 1.4));
            float2 d = float2(q.x, q.y / .36); float k = length(d), an = atan2(d.y, d.x), ring = fbm(float2(k * 10, 0) + 1.0 * float2(cos(an + t * .05 / max(.4, k)), sin(an + t * .05 / max(.4, k))));
            c += mix(float3(.36, .15, .06), float3(.42, .27, .15), fire) * disk * exp(-pow(max(0., k - .35) / .85, 2.)) * smoothstep(.10, .30, k) * (.15 + 1.35 * ring * ring * 1.6);
        } else {
            c = float3(.012, .009, .016) * u.back.x * u.back.x * fbm(q * .8 + t * .01);
        }
        return float4(max(c, 0.) * u.misc.w, 0);
    }

    struct S { float4 pos [[position]]; float2 uv; float2 world; uint id [[flat]]; };
    static float reach(int k) { return k == 6 ? 1.18 : k == 8 ? 3.2 : k == 9 ? 1.02 : k == 10 ? 2.6 : k == 12 ? 2.5 : k == 1 ? 1.15 : 1; }
    vertex S spriteVert(uint v [[vertex_id]], uint i [[instance_id]], constant U &u [[buffer(0)]], const device I *list [[buffer(1)]]) {
        I s = list[i]; int k = int(s.a.x + .5); float2 q = float2(v & 1 ? 1 : -1, v & 2 ? 1 : -1) * reach(k), z = q;
        if (k == 11) z.y *= s.a.y / s.place.z;
        if (k == 7) z.y *= .5;
        float c = cos(s.place.w), n = sin(s.place.w); bool turns = k == 3 || k == 7 || k == 11 || k == 13;
        float2 o = turns ? float2(z.x * c - z.y * n, z.x * n + z.y * c) : z, w = s.place.xy + o * s.place.z;
        return { float4((w - u.cam.xy) * u.cam.zw, 0, 1), q, w, i };
    }

    static float3 crater(float3 n, float f) { float3 g = floor(n * f); float h = hash3(g); float d = length(fract(n * f) - .5 - (h - .5) * .3); return smoothstep(.10, .34, d) * .35 + .65; }

    fragment float4 spriteFrag(S in [[stage_in]], constant U &u [[buffer(0)]], const device I *list [[buffer(1)]], texture2d<float> glyph [[texture(0)]]) {
        I s = list[in.id]; int k = int(s.a.x + .5); float2 q = in.uv; float d = length(q), px = 1 / max(.5, s.place.z * u.misc.y), al = s.color.a, t = u.misc.x; float3 c = s.color.rgb;
        constexpr sampler smp(filter::linear, address::clamp_to_zero);
        if (k == 0) { float g = max(0., exp(-d * d * 5) - .0067); return float4(c * g * al, 0); }
        if (k == 1) {   // 電子のから
            float3 o = 0; float n = s.a.y, a = 0;
            float ring = smoothstep(px * 2.0, 0., abs(d - .92)); o += c * (ring * .75 + .10 * smoothstep(.95, .5, d)); a = .10 * step(d, .92);
            for (int i = 0; i < int(n) && i < 3; i++) { float w = t * 2.6 + s.place.w * 7 + float(i) * 6.2832 / n; float e = length(q - .92 * float2(cos(w), sin(w))); o += float3(.5, .82, 1.1) * exp(-e * e * 60) * 1.5; }
            return float4(o * al, a * al); }
        if (k == 2) {   // 丸い粒。記号つき
            float m = smoothstep(1., 1 - 2 * px, d); if (m <= 0) return 0;
            float3 n = float3(q, sqrt(max(0., 1 - d * d))); float l = .34 + .72 * saturate(dot(n, normalize(float3(-.5, .6, .7)))), sp = pow(saturate(dot(n, normalize(float3(-.35, .5, .85)))), 26.);
            float3 o = c * l + sp * .45;
            if (s.a.y >= 0 && s.place.z * u.misc.y > 9) { float2 g = float2(q.x, -q.y) / 1.5 + .5; if (all(g > 0) && all(g < 1)) { float v = glyph.sample(smp, float2((g.x + fmod(s.a.y, 16.)) / 16, (g.y + floor(s.a.y / 16)) / 9)).r; float lum = dot(c, float3(.3, .6, .1)); o = mix(o, lum > .58 ? float3(.06, .09, .16) : float3(.97), v * .92); } }
            return float4(o * m * al, m * al); }
        if (k == 4) { // 恒星のきらめき（とがった光）
            float g = exp(-d * d * 42) * 2.6 + exp(-d * 6.5) * .5, x = exp(-abs(q.y) * 60) * exp(-abs(q.x) * 4.5) + exp(-abs(q.x) * 60) * exp(-abs(q.y) * 4.5);
            return float4((c * (g + x * .75) + float3(1) * exp(-d * d * 90) * 2) * smoothstep(1., .55, d) * al, 0); }
        if (k == 5) { // 衝撃波
            float2 v = q * 3.2 + s.place.xy * .01; float f = .55 + .9 * fbm(v * 1.6), e = d + (f - .9) * .07;
            float g = exp(-pow((e - .86) / .055, 2.)) + .22 * smoothstep(.2, .86, e) * step(e, .86);
            return float4(c * g * f * smoothstep(1., .94, d) * al * .8, 0); }
        if (k == 3) { // 岩
            float an = atan2(q.y, q.x), sd = s.a.z * 90, R = .74 + .24 * noise(float2(cos(an), sin(an)) * 1.5 + sd), m = smoothstep(R, R - 2.5 * px, d); if (m <= 0) return 0;
            float3 n = normalize(float3(q / R, sqrt(max(.02, 1 - d * d / (R * R)))) + (noise(q * 4 + sd) - .5) * .8);
            float cs = cos(s.place.w), sn = sin(s.place.w); float2 ld = float2(-.72 * cs + .38 * sn, .72 * sn + .38 * cs); float l = saturate(dot(n, normalize(float3(ld, .45))));
            float3 o = c * (.10 + l) * (.7 + .5 * noise(q * 5 + sd)) + float3(1.5, .5, .14) * s.a.y * (.3 + noise(q * 3 + sd));
            return float4(o * m * al, m * al); }
        if (k == 6) { // 大きく見る星
            float molten = s.a.y, sea = s.a.z, green = s.a.w, ice = s.b.x, cloud = s.b.y, lights = s.b.z, spin = s.b.w;
            float3 L = normalize(float3(-.72, .38, .52));
            float air = max(max(sea, cloud), ice * .5);
            float3 tone = mix(float3(1, .42, .16) * molten, float3(.32, .60, 1) * air, saturate(1 - molten * 1.4));
            if (d >= 1) { float g = exp(-(d - 1) * 26) * saturate(.25 + dot(float2(q / d), normalize(L.xy)) * .8); return float4(tone * g * .75 * smoothstep(1.18, 1.1, d) * al, 0); }
            float3 n = float3(q, sqrt(1 - d * d)); float cs = cos(spin), sn = sin(spin); float3 g = float3(n.x * cs - n.z * sn, n.y, n.x * sn + n.z * cs);
            float3 warp = float3(noise3(g * 2.1 + 5), noise3(g * 2.1 + 19), noise3(g * 2.1 + 37)) - .5;
            float h = fbm3(g * 1.55 + warp * .9 + 3.1, 6), fine = fbm3(g * 9 + 2, 4), lat = abs(g.y);
            float sun = dot(n, L), lit = smoothstep(-.10, .62, sun);
            float edge = mix(.24, .66, sea), above = h - edge; bool land = above > 0 || sea < .01;
            float bump = fbm3(g * 7 + 8, 5) - fbm3((g + float3(-.012, .008, 0)) * 7 + 8, 5); float dhx = fbm3((g + float3(.02, 0, 0)) * 1.55 + warp * .9 + 3.1, 5) - h; lit *= saturate(1 - (land ? dhx * 9 + bump * 4.5 : 0));
            float3 rock = mix(float3(.24, .17, .13), float3(.58, .45, .33), saturate(fine * 1.7 - .35 + above));
            float wet = noise3(g * 3 + 40), belt = smoothstep(.18, .34, abs(lat - .42) + wet * .22);
            float3 plant = mix(float3(.10, .27, .10), float3(.24, .36, .13), fine);
            float3 o = mix(rock, plant, green * saturate(belt * 1.3) * smoothstep(.30, .06, above) * .95);
            o = mix(o, float3(.62, .52, .38), green * (1 - belt) * .6);
            if (!land) { float deep = saturate(-above * 9); o = mix(float3(.09, .42, .50), float3(.015, .085, .24), deep); o = mix(o, float3(.12, .32, .20), green < .3 ? green * 2 * (1 - deep) : 0); o += float3(1, .92, .78) * pow(saturate(dot(reflect(-L, n), float3(0, 0, 1))), 44.) * .85; }
            float cap = smoothstep(1.02 - ice * 1.1, 1.10 - ice * 1.1, lat + (fine - .45) * .28 + (land ? .06 : 0)); o = mix(o, float3(.86, .92, .98), cap * step(.004, ice));
            // マグマのひび
            float cr = abs(fbm3(g * 3.2 + warp * 2 + float3(0, t * .015, 0), 5) - .47) * 9, pool = smoothstep(.62, .30, h + .25 - molten * .42);
            float glow = saturate(molten * 1.5) * (exp(-cr * (3.4 - molten * 2.4)) + pool * .8 * molten);
            o = mix(o, float3(.13, .095, .085) * (.5 + fine), saturate(molten * 2.2));
            float hit = 0;
            if (s.c.w >= 0) { float r = distance(g, normalize(s.c.xyz)), a = s.c.w; hit = exp(-r * r * 90) * exp(-a * .55) * 2.6 + exp(-pow((r - a * .34) / .045, 2.)) * exp(-a * .8) * 1.1; o *= 1 - .6 * exp(-r * r * 60) * exp(-a * .25); }
            float3 cg = g * 2.3 + float3(t * .012, 0, t * .008); float cl = fbm3(cg + (fbm3(cg * 1.7, 3) - .5) * 1.7 + float3(0, lat * 1.5, 0), 5); cl = smoothstep(.76 - cloud * .56, .92 - cloud * .42, cl);
            o = mix(o, mix(float3(.93, .95, 1), float3(.74, .66, .58), saturate(cloud * 1.6 - 1)), cl * .92 * step(.01, cloud));
            o *= lit * float3(1.12, 1.05, .96) + .018;
            o += float3(1.9, .50, .10) * glow * (1 - cl * .7) + float3(1.6, .75, .30) * hit;
            // 夜の側の、町の灯り
            if (lights > 0 && land && cap < .5) { float3 v = g * 46; float w = hash3(floor(v)), e = length(fract(v) - .5); float where = smoothstep(.44, .62, noise3(g * 6 + 9)); o += float3(1.5, .92, .42) * step(.38, w) * exp(-e * e * 20) * where * smoothstep(.06, -.12, sun) * lights * (1 - cl * .8) * 1.5; }
            float rim = pow(1 - n.z, 2.6); o += tone * rim * (.22 + lit) * .85;
            float m = smoothstep(1., 1 - 1.6 * px, d); return float4(o * m * al, m * al); }
        if (k == 7) { // 光の波
            float n = max(1., 7 / s.a.y), env = exp(-q.x * q.x * 5) * smoothstep(1., .6, abs(q.x)), y = sin(q.x * n * 3.1416 - t * 6 / s.a.y) * .5 * env, slope = abs(cos(q.x * n * 3.1416 - t * 6 / s.a.y)) * n * 1.57 * env * .5;
            float e = abs(q.y - y) / sqrt(1 + slope * slope * .25), w = max(px * 2.6, .02); return float4(c * (exp(-e * e / (w * w)) + .16 * exp(-e * 9) * env) * env * al, 0); }
        if (k == 8) { // ブラックホール
            float glow = s.a.y, y = q.y * 3.1, r = length(float2(q.x, y)), an = atan2(y, q.x);
            float disk = smoothstep(1.15, 1.5, r) * exp(-(r - 1.4) * 1.5) * (.55 + .8 * noise(float2(r * 6, 0) + 1.6 * float2(cos(an - t * 1.2), sin(an - t * 1.2)))) * (1 + .55 * -q.x / max(.3, d)), front = q.y < 0 ? 1. : smoothstep(.95, 1.02, d);
            float bend = exp(-pow((d - 1.18) / .10, 2.)), ph = exp(-pow((d - 1.04) / .035, 2.));
            float3 o = c * (disk * front * 1.5 + bend * .8) * glow + (c * .5 + float3(.35, .42, .55)) * ph * (.30 + .7 * glow);
            float hole = smoothstep(1.03, .97, d); o = mix(o, c * disk * 1.5 * glow * step(q.y, 0.), hole);
            return float4(o * smoothstep(3.2, 2.2, d) * al, hole * al); }
        if (k == 9) { // 軌道
            float2 e = float2(q.x, q.y / s.a.y); float r = length(e); float2 gr = float2(e.x, e.y / s.a.y) / max(.001, r); float w = abs(r - 1) / length(gr) / px;
            return float4(c * exp(-w * w * .55) * al, 0); }
        if (k == 10) { // 太陽
            float red = s.a.y; float3 hot = mix(float3(1, .90, .66), float3(1, .27, .075), saturate(red)); hot = mix(hot, float3(.80, .90, 1.1), saturate(-red * 3));
            float an = atan2(q.y, q.x);
            if (d >= 1) { float f = .72 + .5 * noise(2.6 * float2(cos(an), sin(an)) + d * .8 - t * .12) , g = exp(-(d - 1) * 3.6) * .75 * f + exp(-(d - 1) * 14) * .8; return float4(hot * hot * g * smoothstep(2.6, 1.7, d) * al, 0); }
            float3 n = float3(q, sqrt(1 - d * d)); float sp = t * .05; float3 g = float3(n.x * cos(sp) - n.z * sin(sp), n.y, n.x * sin(sp) + n.z * cos(sp));
            float big = fbm3(g * mix(7., 2.6, saturate(red)) + t * .05, 5), tiny = fbm3(g * 22 + t * .12, 3), limb = pow(n.z, .55);
            float3 o = hot * (.55 + 1.5 * big * (.6 + .7 * tiny)) * (.36 + .85 * limb) * mix(1.35, .80, saturate(red)); o += float3(1, .55, .2) * pow(1 - n.z, 3.) * .7;
            float m = smoothstep(1., 1 - 2 * px, d); return float4(o * m * al + hot * hot * (1 - m) * al, m * al); }
        if (k == 11) { float m = smoothstep(1., .6, abs(q.y)); return float4(c * m * al * (1 - .5 * abs(q.y)), m * al); }
        if (k == 12) { // 小さく見る星。0 月 1 水星 2 金星 3 地球 4 火星 5 木星 6 土星 7 天王星 8 海王星
            int e = int(s.a.y + .5); float burn = s.a.z; float3 L = normalize(s.b.xyz); float3 o = 0; float a = 0;
            if (d < 1) {
                float3 n = float3(q, sqrt(1 - d * d)); float sp = s.b.w, cs = cos(sp), sn = sin(sp); float3 g = float3(n.x * cs - n.z * sn, n.y, n.x * sn + n.z * cs); float f = fbm3(g * 3 + float(e) * 7, 5), y = n.y;
                if (e == 0) { o = mix(float3(.40), float3(.74, .73, .70), smoothstep(.36, .56, f)) * crater(g, 5) * crater(g + 3, 9); }
                else if (e == 1) o = float3(.62, .55, .49) * (.5 + f) * crater(g, 5);
                else if (e == 2) o = mix(float3(.86, .68, .40), float3(.97, .88, .66), fbm3(g * float3(1.5, 5, 1.5), 4));
                else if (e == 3) { float h = fbm3(g * 1.55 + 3.1, 5); float sea = s.c.x, ice = s.c.y; bool mild = sea > .05 && ice < .8; o = h > mix(.24, .66, sea) ? mix(mild ? float3(.16, .34, .13) : float3(.42, .33, .25), float3(.55, .45, .30), f) : float3(.03, .16, .42); o = mix(o, float3(.95), saturate(smoothstep(.50, .66, fbm3(g * 3.2 + t * .02, 4)) * step(.05, sea) + smoothstep(1. - ice * 1.1, 1.08 - ice * 1.1, abs(y)) * step(.004, ice))); }
                else if (e == 4) { o = mix(float3(.46, .20, .11), float3(.82, .44, .25), f * 1.2); o = mix(o, float3(.95), smoothstep(.88, .95, abs(y))); }
                else if (e == 5) { float b = y * 9 + (f - .5) * 2.4; o = mix(float3(.60, .40, .27), float3(.95, .86, .72), .5 + .5 * sin(b * 2)); o = mix(o, float3(.80, .32, .19), smoothstep(.24, .12, length((g.xy - float2(.3, -.36)) * float2(1, 1.8))) * step(0., g.z)); }
                else if (e == 6) o = mix(float3(.74, .60, .38), float3(.96, .87, .64), .5 + .5 * sin(y * 13 + (f - .5)));
                else if (e == 7) o = float3(.55, .84, .88) * (.86 + .2 * f);
                else o = mix(float3(.14, .28, .80), float3(.32, .52, .98), f);
                float l = smoothstep(-.12, .8, dot(n, L)); o = mix(o, float3(.20, .12, .09) * (.5 + f), saturate(burn * 1.4)); o = o * (l * 1.15 + .035);
                o += float3(1.6, .45, .10) * burn * (exp(-abs(f - .46) * 26) + .25);
                a = smoothstep(1., 1 - 2 * px, d); o *= a;
            }
            if (e == 6) { float2 v = float2(q.x, (q.y + q.x * .12) / .30); float r = length(v), m = smoothstep(1.28, 1.34, r) * smoothstep(2.35, 2.25, r) * (1 - .85 * smoothstep(.05, .0, abs(r - 1.92))) * (.55 + .45 * sin(r * 22)); if (q.y + q.x * .12 < 0 || d >= 1) { o = mix(o, float3(.80, .70, .52) * .85, m * .85); a = max(a, m * .85); } }
            if (e == 7) { float w = abs(length(float2(q.x / .34, q.y)) - 1.75); float m = smoothstep(max(.06, px * 3), 0., w) * .30; if (q.x > 0 || d >= 1) { o += float3(.6, .8, .9) * m; } }
            return float4(o * al, a * al); }
        if (k == 14) { float g = smoothstep(1., .35, d); return float4(c * g * al, g * al); }
        if (k == 13) { float2 e = float2(q.x, q.y * 2.4); float r = length(e); return float4(c * (exp(-r * r * 6) + 1.4 * exp(-r * r * 60)) * smoothstep(1., .7, r) * al, 0); }
        return 0;
    }

    // 仕上げ。明るいところをにじませ、フィルムのようにまとめる
    struct P { float4 a; };
    fragment float4 finish(F in [[stage_in]], constant P &p [[buffer(0)]], texture2d<float> tex [[texture(0)]]) {
        constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge);
        float2 v = in.uv * float2(.5, -.5) + .5; float3 c = tex.sample(smp, v, level(0)).rgb, b = 0; float2 px = 1 / float2(tex.get_width(), tex.get_height());
        for (int i = 2; i < 7; i++) { float2 o = px * exp2(float(i)) * .5; float l = i;
            b += (tex.sample(smp, v + o, level(l)).rgb + tex.sample(smp, v - o, level(l)).rgb + tex.sample(smp, v + float2(o.x, -o.y), level(l)).rgb + tex.sample(smp, v + float2(-o.x, o.y), level(l)).rgb) * .25; }
        c += b * .085;
        if (p.a.x > .5) { // 熱で見る
            float h = dot(c, float3(.45, .35, .20)); h = saturate(pow(saturate(h * .95), .62) + p.a.y);
            float3 o = mix(float3(.02, .01, .07), float3(.36, .03, .45), smoothstep(0., .28, h)); o = mix(o, float3(.88, .20, .26), smoothstep(.22, .50, h)); o = mix(o, float3(1, .64, .12), smoothstep(.46, .74, h)); o = mix(o, float3(1, .99, .84), smoothstep(.72, 1., h)); c = o;
        } else { c = max(c, 0.) * 1.05; c = saturate((c * (2.51 * c + .20)) / (c * (2.43 * c + .66) + .19)); }
        c += (hash(floor(in.pos.xy) + p.a.z) - .5) * .012;
        return float4(c, 1);
    }
    """
}
