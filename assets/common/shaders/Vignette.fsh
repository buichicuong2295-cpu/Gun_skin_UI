// Các biến varying được truyền từ vertex shader
varying vec2 v_texCoord;        // Tọa độ texture cho fragment hiện tại
varying vec4 v_fragmentColor;   // Màu fragment để tạo hiệu ứng nhuộm màu

// Các biến uniform được thiết lập từ CPU
uniform float u_vignetteIntensity;  // Điều chỉnh độ mạnh của hiệu ứng vignette (cao hơn = mạnh hơn)
uniform float u_vignetteRoundness;  // Điều chỉnh độ mềm của viền vignette (cao hơn = mềm hơn)
uniform vec4 u_vignetteColor;       // Màu của hiệu ứng vignette (thường là màu tối)

void main()
{
    // Lấy màu từ texture tại tọa độ hiện tại
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    
    // Điểm trung tâm của texture (0.5, 0.5 là điểm giữa)
    vec2 center = vec2(0.5, 0.5);
    
    // Tính khoảng cách từ điểm hiện tại đến trung tâm
    // hàm distance() trả về độ dài vector giữa hai điểm
    float dist = distance(v_texCoord, center);
    
    // Tạo hiệu ứng vignette bằng hàm smoothstep
    // smoothstep(edge0, edge1, x) trả về:
    // - 0.0 nếu x <= edge0
    // - 1.0 nếu x >= edge1
    // - Nội suy mượt giữa 0 và 1 nếu edge0 < x < edge1
    float vignette = 1.0 - smoothstep(0.0, u_vignetteRoundness, dist * u_vignetteIntensity);
    
    // Trộn màu texture gốc với màu vignette
    // mix(x, y, a) trả về x * (1.0 - a) + y * a
    // Khi vignette = 1.0, giữ nguyên màu gốc
    // Khi vignette giảm, pha trộn với màu vignette
    vec4 finalColor = mix(tex, u_vignetteColor, 1.0 - vignette);
    
    // Áp dụng màu fragment (để nhuộm màu) và xuất màu cuối cùng
    gl_FragColor = finalColor * v_fragmentColor;

      // Ignore transparent pixels
    if (tex.a < 0.01) {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0);
    }
} 