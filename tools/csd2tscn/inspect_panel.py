from pathlib import Path
import tempfile
from parser import parse_csd
from resources import ResourceRegistry
from converter import TSCNConverter
sample = '''<Root>
  <PropertyGroup Name="PanelScene" Type="Node" />
  <Content>
    <Content>
      <ObjectData Name="RootNode" ctype="GameNodeObjectData" Tag="1" ActionTag="1">
        <Size X="300" Y="200" />
        <Position X="0" Y="0" />
        <AnchorPoint ScaleX="0" ScaleY="0" />
        <Children>
          <AbstractNodeData Name="SimplePanel" ctype="PanelObjectData" Tag="2" ActionTag="2" BackColorAlpha="0">
            <Size X="200" Y="100" />
            <Position X="10" Y="10" />
            <AnchorPoint ScaleX="0" ScaleY="0" />
          </AbstractNodeData>
        </Children>
      </ObjectData>
    </Content>
  </Content>
</Root>'''
with tempfile.TemporaryDirectory() as temp_dir:
    p = Path(temp_dir) / 'tmp.csd'
    p.write_text(sample, encoding='utf-8')
    csd = parse_csd(str(p))
    converter = TSCNConverter(ResourceRegistry())
    print(converter.convert(csd))
