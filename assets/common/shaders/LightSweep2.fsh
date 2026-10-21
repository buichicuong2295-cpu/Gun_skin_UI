#ifdef GL_ES
precision mediump float;
#endif

varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

uniform float u_pivot;
uniform float u_angle;
uniform float u_width;
uniform float u_bright;

void main()
{
    // truc toa do o goc tren ben trai nen phai them dau -
    float angle = - radians(u_angle);
    // dung duong cheo bang tan -> mo rong range c_x -> chia cho abs cos de fit lai range
    float w = u_width / abs(cos(angle));
    // origin pivot se o 0.5, 0.5
    float dx = 0.5 - u_pivot;
    // duong thang di qua diem 0.5, 0.5 voi goc angle
    float c_x = v_transformTexCoord.y - ((v_transformTexCoord.x + dx) - 0.5) * tan(angle);
    // gioi han width
    float max_x = 0.5 + w * 0.5;
    float min_x = 0.5 - w * 0.5;
    if (c_x <= min_x || c_x >= max_x) {
        c_x = 0.0;
    } else {
        // normalize tu min_x, max_x ve 0.0, 1.0
        c_x = (c_x - min_x) / w;
    }
    // dung sin de lam min duong sang trong khoang c_x 0.0, 1.0 -> sang nhat o 90deg -> 0.5
    float col = sin(radians(c_x * 180.));
    // hoi linear -> mu col len de tao hieu ung don anh sang vao diem giua
    col *= col * col * col;
    // bo gia tri am
    col = clamp(col, 0., 1.0);
    // gioi han do sang theo u_bright
    col = col * u_bright;
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    gl_FragColor = (tex + vec4(col) * tex.a) * v_fragmentColor;
}