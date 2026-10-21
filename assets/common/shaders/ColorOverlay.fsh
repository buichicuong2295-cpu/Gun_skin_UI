varying vec2 v_texCoord;
varying vec4 v_fragmentColor;

uniform vec4 u_overlayColor;
uniform float u_blendMode; // 0: multiply, 1: screen, 2: overlay

void main()
{
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    
    vec4 multiply = tex * u_overlayColor;
    vec4 screen = 1.0 - (1.0 - tex) * (1.0 - u_overlayColor);
    vec4 overlay = mix(multiply, screen, step(0.5, tex.r));
    
    vec4 finalColor;
    if (u_blendMode < 0.5) {
        finalColor = multiply;
    } else if (u_blendMode < 1.5) {
        finalColor = screen;
    } else {
        finalColor = overlay;
    }
    
    gl_FragColor = finalColor * v_fragmentColor;

    // Ignore transparent pixels
    if (tex.a < 0.01) {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0);
    }
} 