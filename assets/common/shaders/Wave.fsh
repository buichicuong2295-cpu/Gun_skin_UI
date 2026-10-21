// Các biến varying được truyền từ vertex shader
varying vec2 v_texCoord;        // Tọa độ texture
varying vec4 v_fragmentColor;   // Màu sắc của fragment

// Các uniform variables được truyền từ CPU
uniform float u_time;           // Thời gian để tạo animation
uniform float u_waveAmount;     // Độ mạnh của hiệu ứng sóng
uniform float u_waveFrequency;  // Tần số của sóng
uniform vec2 u_textureSize;     // Kích thước thực của texture

void main()
{
    // Tạo tọa độ mới cho texture dựa trên hiệu ứng sóng
    vec2 waveCoord = v_texCoord;
    
    // Tính toán offset cho hiệu ứng sóng
    float waveOffset = sin(v_texCoord.y * u_waveFrequency + u_time) * u_waveAmount;
    
    // Áp dụng offset cho tọa độ x
    waveCoord.x += waveOffset;
    
    // Đảm bảo tọa độ nằm trong khoảng [0, 1]
    waveCoord = fract(waveCoord);
    
    // Lấy màu từ texture với tọa độ đã được biến đổi
    // Sử dụng GL_LINEAR để làm mịn các cạnh
    vec4 waveColor = texture2D(CC_Texture0, waveCoord);
    
    // Kết hợp màu texture với màu fragment và xuất ra
    gl_FragColor = waveColor * v_fragmentColor;
} 