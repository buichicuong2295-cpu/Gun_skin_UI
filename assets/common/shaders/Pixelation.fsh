varying vec2 v_texCoord;
varying vec4 v_fragmentColor;

uniform float u_pixelSize;
uniform vec2 u_textureSize;

void main()
{
    // Tính toán tọa độ mới cho pixelation
    vec2 pixelatedCoord = floor(v_texCoord * u_textureSize / u_pixelSize) * u_pixelSize / u_textureSize;
    
    // Lấy màu từ texture tại tọa độ đã được pixelation
    vec4 pixelatedColor = texture2D(CC_Texture0, pixelatedCoord);
    
    // Kết hợp màu pixelation với màu fragment
    gl_FragColor = pixelatedColor * v_fragmentColor;
}