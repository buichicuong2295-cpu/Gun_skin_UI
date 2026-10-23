// Lap lanh kieu mat cat kim cuong (low-poly): phu len sprite mot luoi tam giac co dinh xo lech ngau
// nhien, nen moi tam giac mot hinh dang/goc khac nhau. Moi mat co phap tuyen nghieng ngau nhien,
// nguon sang quay vong -> mat nao huong dung nguon sang thi loe len. Them sao 4 canh nhap nhay o
// mot so dinh va mot dai sang cheo keo cum mat sang chay qua the.
//
// uv lay tu v_transformTexCoord (BaseVsh) => 0..1 tren dung frame, ke ca frame xoay trong atlas.
// Moi thanh phan theo thoi gian deu tuan hoan theo u_period (JS quan u_time trong 0..u_period)
// de float khong mat do chinh xac khi popup mo lau.
// u_seed khac nhau giua cac sprite => luoi, huong quay sang, huong quet va nhip sao deu khac nhau.
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#endif

varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

uniform float u_time;
uniform float u_period;     // chu ky vong lap cua u_time (giay), phai chia het cho 3 va 6 (nhip sao, nhip mau)
uniform float u_aspect;     // cao / rong cua frame, de tam giac khong bi bop meo
uniform vec2 u_seed;        // hat giong rieng cua tung sprite (JS random), khong khai bao trong .material
uniform float u_cells;      // so o luoi theo chieu ngang, moi o chia 2 tam giac
uniform float u_jitter;     // do xo lech dinh (0 = luoi deu, <= 0.35 de tam giac khong lat)
uniform float u_tilt;       // do nghieng toi da cua mat (0 = phang, khong loe)
uniform float u_sharp;      // do sac cua vet loe tren mat
uniform float u_glint;      // cuong do loe mat
uniform float u_spin;       // so vong quay cua nguon sang / chu ky - PHAI la so nguyen de noi vong khong giat
uniform float u_sweeps;     // so lan dai sang quet qua the / chu ky - PHAI la so nguyen
uniform float u_edge;       // cuong do vien mat cat
uniform float u_star;       // cuong do sao
uniform float u_starRate;   // ti le dinh co sao (0..1)

const float PI2 = 6.2831853;

// hash khong dung sin*43758 de van on o mediump
float hash12(vec2 p)
{
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p)
{
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// pastel ngu sac nhu anh tan sac cua kim cuong
vec3 prism(float h)
{
    vec3 c = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
    return mix(vec3(1.0), c, 0.35);
}

float cross2(vec2 a, vec2 b)
{
    return a.x * b.y - a.y * b.x;
}

// dinh luoi da xo lech cua o id
vec2 vertexAt(vec2 id)
{
    return id + (hash22(id + u_seed) - 0.5) * 2.0 * u_jitter;
}

// p nam trong tam giac abc thi ghi lai tam giac + id cua no
void testTri(vec2 p, vec2 a, vec2 b, vec2 c, vec2 id,
             inout vec2 ta, inout vec2 tb, inout vec2 tc, inout vec2 tid)
{
    float d1 = cross2(b - a, p - a);
    float d2 = cross2(c - b, p - b);
    float d3 = cross2(a - c, p - c);
    bool hasNeg = d1 < 0.0 || d2 < 0.0 || d3 < 0.0;
    bool hasPos = d1 > 0.0 || d2 > 0.0 || d3 > 0.0;
    if (!(hasNeg && hasPos)) {
        ta = a; tb = b; tc = c; tid = id;
    }
}

float distToLine(vec2 p, vec2 a, vec2 b)
{
    vec2 ab = b - a;
    return abs(cross2(ab, p - a)) / max(length(ab), 1e-4);
}

void main()
{
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    if (tex.a < 0.01) {
        gl_FragColor = tex * v_fragmentColor;
        return;
    }

    // so vong cua tung thanh phan trong mot chu ky -> so nguyen thi noi vong khong giat
    float cycle = u_time / u_period;
    vec2 seedRnd = hash22(u_seed * 1.37 + 7.1);

    vec2 p = vec2(v_transformTexCoord.x, v_transformTexCoord.y * u_aspect) * u_cells;
    vec2 base = floor(p);

    // dinh xo lech nen p co the roi vao tam giac cua o ben canh: quet 3x3 o quanh no.
    // Tien quet luon sao o dinh (moi o lay dinh goc duoi-trai cua no).
    vec2 ta = vec2(0.0), tb = vec2(0.0), tc = vec2(0.0), tid = vec2(0.0);
    float star = 0.0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 id = base + vec2(float(i), float(j));
            vec2 p00 = vertexAt(id);
            vec2 p10 = vertexAt(id + vec2(1.0, 0.0));
            vec2 p01 = vertexAt(id + vec2(0.0, 1.0));
            vec2 p11 = vertexAt(id + vec2(1.0, 1.0));

            // duong cheo chia o doi ngau nhien theo tung o => tam giac quay nhieu huong
            if (hash12(id + u_seed + 5.3) > 0.5) {
                testTri(p, p00, p10, p11, id * 2.0, ta, tb, tc, tid);
                testTri(p, p00, p11, p01, id * 2.0 + vec2(1.0, 0.0), ta, tb, tc, tid);
            } else {
                testTri(p, p00, p10, p01, id * 2.0, ta, tb, tc, tid);
                testTri(p, p10, p11, p01, id * 2.0 + vec2(1.0, 0.0), ta, tb, tc, tid);
            }

            // sao 4 canh o dinh p00, nhap nhay moi 3 giay (u_period phai chia het cho 3), lech pha ngau nhien
            vec2 starRnd = hash22(id + u_seed + 91.0);
            if (starRnd.x < u_starRate) {
                float blink = sin((u_time / 3.0 + starRnd.y) * PI2);
                blink = pow(max(blink, 0.0), 8.0);
                vec2 g = abs(p - p00);
                float rays = max(0.0, 1.0 - g.x * 3.5) * max(0.0, 1.0 - g.y * 28.0)
                           + max(0.0, 1.0 - g.y * 3.5) * max(0.0, 1.0 - g.x * 28.0);
                float core = max(0.0, 1.0 - length(g) * 5.0);
                star += (rays + core * core * 2.0) * blink;
            }
        }
    }

    vec2 rnd = hash22(tid + u_seed) * 2.0 - 1.0;
    vec3 normal = normalize(vec3(rnd * u_tilt, 1.0));

    // nguon sang quay u_spin vong / chu ky, chieu quay va goc bat dau tuy seed
    float dir = seedRnd.x > 0.5 ? 1.0 : -1.0;
    float la = (cycle * u_spin * dir + seedRnd.y) * PI2;
    vec3 light = normalize(vec3(cos(la), sin(la), 0.9));
    float glint = pow(max(dot(normal, light), 0.0), u_sharp);

    // dai sang quet qua the u_sweeps lan / chu ky, huong quet tuy seed, gom cac mat loe thanh vet chay
    float sa = seedRnd.x * PI2;
    float sweep = fract(dot(v_transformTexCoord, vec2(cos(sa), sin(sa))) * 0.5 - cycle * u_sweeps);
    float band = smoothstep(0.0, 0.25, sweep) * smoothstep(0.5, 0.25, sweep);
    glint *= 0.375 + 0.625 * band;

    // do doc tren mat: sang dan tu mot canh sang dinh doi dien (chon dinh ngau nhien) -> mat loe
    // ra khoi co chieu sau, khong phai mang mau phang
    float area = cross2(tb - ta, tc - ta);
    vec3 bary = vec3(cross2(tc - tb, p - tb), cross2(ta - tc, p - tc), cross2(tb - ta, p - ta)) / area;
    float k = hash12(tid + u_seed + 3.7);
    float grad = k < 0.333 ? bary.x : (k < 0.667 ? bary.y : bary.z);
    glint *= 0.425 + 0.575 * clamp(grad, 0.0, 1.0);

    // vien mat cat
    float dEdge = min(distToLine(p, ta, tb), min(distToLine(p, tb, tc), distToLine(p, tc, ta)));
    float edge = 1.0 - smoothstep(0.0, 0.03, dEdge);

    // sac mau troi het mot vong moi 6 giay (u_period phai chia het cho 6)
    vec3 facetCol = prism(hash12(tid + u_seed + 17.0) + u_time / 6.0);
    vec3 add = facetCol * glint * u_glint
             + vec3(edge * u_edge * (0.4 + band))
             + vec3(1.0, 0.97, 0.9) * star * u_star;

    // blend kieu screen: sang len nhung khong bao gio vuot trang, khong bet thanh khoi. Texture
    // premultiplied alpha nen "trang" o day la tex.a, mep trong suot vi vay cung khong bi loang.
    add = clamp(add, 0.0, 1.0);
    gl_FragColor = vec4(tex.rgb + add * (vec3(tex.a) - tex.rgb), tex.a) * v_fragmentColor;
}
