varying vec2 v_texCoord;
varying vec2 v_transformTexCoord;
varying vec4 v_fragmentColor;

uniform float x_percent;

void main()
{
    if (v_transformTexCoord.x > x_percent) discard;

    gl_FragColor = v_fragmentColor * texture2D(CC_Texture0, v_texCoord);
}