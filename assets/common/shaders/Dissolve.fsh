varying vec2 v_texCoord;
varying vec4 v_fragmentColor;

uniform float u_dissolveAmount;

float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898,78.233))) * 43758.5453123);
}

void main()
{
    vec4 tex = texture2D(CC_Texture0, v_texCoord);
    float noise = random(v_texCoord);
    float dissolve = smoothstep(u_dissolveAmount - 0.1, u_dissolveAmount, noise);
    
    // Mix with transparent color instead of dissolve color
    vec4 finalColor = mix(tex, vec4(0.0, 0.0, 0.0, 0.0), dissolve);
    gl_FragColor = finalColor * v_fragmentColor;
    
    // Ignore transparent pixels
    if (tex.a < 0.01) {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0);
    }
} 