// TEST/DEMO shader - nen kim cuong lap lanh (iridescent foil)
// Dung voi sprite bake tu cc.RenderTexture => texType LOCAL_TEXTURE
// => v_transformTexCoord trai deu 0..1 tren toan khoi.
#ifdef GL_ES
precision mediump float;
#endif

varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

uniform float u_time;
uniform float u_speed;
uniform float u_bands;
uniform float u_specSharp;
uniform float u_sat;      // 0 = trang bang, 1 = cau vong day
uniform float u_bright;

void main()
{
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    vec2 uv = v_transformTexCoord;

    float t = u_time * u_speed;

    // dai mau iridescent chay cheo
    float h = fract(uv.x * 0.75 - uv.y * 0.35 + t);
    vec3 iri = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);

    // pha trang -> chat kim cuong pastel, khong ruc nhu cau vong
    iri = mix(vec3(0.90, 0.95, 1.0), iri, u_sat);

    // van sang sac net chay nguoc chieu
    float band = sin((uv.x + uv.y * 0.4) * u_bands - t * 9.0);
    float spec = pow(max(band, 0.0), u_specSharp);

    // gradient dung tao khoi
    float shade = mix(0.72, 1.18, uv.y) * u_bright;

    // GIU tex.rgb lam mask sang/toi: glyph trang -> an foil,
    // outline den -> van den. Nho vay outline khong bi nuot.
    float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
    vec3 rgb = iri * shade * tex.rgb + vec3(spec) * lum;

    gl_FragColor = vec4(rgb, tex.a) * v_fragmentColor;
}
