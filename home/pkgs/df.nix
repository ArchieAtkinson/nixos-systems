{ runCommand, dwarf-fortress-packages }:

let
  nagidal = runCommand "df-font-nagidal24x24shade" { } ''
    mkdir -p $out/data/art
    cp ${./df/Nagidal24x24shade.png} $out/data/art/Nagidal24x24shade.png
  '';
in
dwarf-fortress-packages.dwarf-fortress_0_47_05.override {
  extraPackages = [ nagidal ];
  settings.init = {
    WINDOWED = false;
    FULLSCREENX = 0; # 0 = monitor's native mode
    FULLSCREENY = 0;
    BLACK_SPACE = false;
    FULLFONT = "Nagidal24x24shade.png";
    TRUETYPE = false;
  };
}
