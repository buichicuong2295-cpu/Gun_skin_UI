// Input variables from vertex shader
varying vec2 v_texCoord;        // Texture coordinates
varying vec4 v_fragmentColor;   // Fragment color for tinting

// Uniform variables that can be set from CPU
uniform float u_scanlineIntensity;  // Controls how strong the scanline effect is (0.0 to 1.0)
uniform float u_scanlineCount;      // Controls how many scanlines appear (higher = more lines)
uniform float u_time;              // Time value for animation

void main()
{
    // Sample the texture at current coordinate
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    
    // Create scanline effect using sine wave
    // v_texCoord.y * u_scanlineCount creates the line pattern
    // u_time makes the lines move over time
    // 0.5 + 0.5 converts the sine wave from [-1,1] to [0,1] range
    float scanline = sin(v_texCoord.y * u_scanlineCount + u_time) * 0.5 + 0.5;
    
    // Apply scanline effect to texture
    // Higher scanline value = darker pixel
    vec4 scanlineColor = tex * (1.0 - scanline * u_scanlineIntensity);
    
    // Apply fragment color (for tinting) and output final color
    gl_FragColor = scanlineColor * v_fragmentColor;
} 