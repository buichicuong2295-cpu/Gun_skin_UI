uniform vec4 u_borderColor;
uniform float u_borderWidth;
uniform vec2 u_imageSize;

varying vec2 v_texCoord;
void main() {
    vec4 color = texture2D(CC_Texture0, v_texCoord);
    
    // Tính khoảng cách từ edge
    float alpha = color.a;
    vec2 uv = v_texCoord * u_imageSize;
    vec2 border = vec2(u_borderWidth);
    vec2 delta = fwidth(uv) * 3;
    vec2 efd = smoothstep(border - delta, border, uv) * 
              smoothstep(border - delta, border, u_imageSize - uv);
    
    // Mix border color với original color
    float borderAlpha = (1.0 - min(efd.x, efd.y)) * step(0.1, alpha);
    gl_FragColor = mix(color, u_borderColor, borderAlpha);
}