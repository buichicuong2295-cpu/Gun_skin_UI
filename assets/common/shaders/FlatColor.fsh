varying vec2 v_texCoord;
varying vec4 v_fragmentColor;

// Split color into separate components
uniform float u_targetColorR;
uniform float u_targetColorG;
uniform float u_targetColorB;
uniform float u_targetColorA;

void main()
{
    // Get the original texture color
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    
    // Add anti-aliasing for edges
    float edge = 0.8;
    float alpha = smoothstep(0.0, edge, tex.a);
    
    // Only apply the target color if the pixel is not transparent
    if (alpha > 0.0) {
        gl_FragColor = vec4(u_targetColorR, u_targetColorG, u_targetColorB, alpha) * v_fragmentColor;
    } else {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0); // Keep transparent pixels transparent
    }
} 