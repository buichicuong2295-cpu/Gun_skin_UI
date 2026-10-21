varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

void main()
{
    float x = v_transformTexCoord.x;
    float y = v_transformTexCoord.y;
    if (x < 0.0) discard;
    gl_FragColor = v_fragmentColor * texture2D(CC_Texture0, v_texCoord);
}