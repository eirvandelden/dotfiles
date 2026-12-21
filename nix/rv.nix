# rv, the Ruby version manager, from its static musl release binary: no glibc patching, so it runs on
# any Linux. Update: change `version`, then copy each sha256 from the release's sha256.sum.
{ stdenvNoCC, fetchurl, lib, system }:

let
  version = "0.7.2";
  sources = {
    x86_64-linux = {
      arch = "x86_64";
      sha256 = "08e3405bd7f56f8544888ef8cddc7f7b4c8116152b7a4e8059ae8d6c3ed1a263";
    };
    aarch64-linux = {
      arch = "aarch64";
      sha256 = "599c9b7e189af30b37412077fd3490594e78c596336a0356cb230f999feec853";
    };
  };
  source = sources.${system};
in
stdenvNoCC.mkDerivation {
  pname = "rv";
  inherit version;

  src = fetchurl {
    url = "https://github.com/spinel-coop/rv/releases/download/v${version}/rv-${source.arch}-unknown-linux-musl.tar.xz";
    inherit (source) sha256;
  };

  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    find . -type f -perm -u+x -name 'rv*' -exec install -m755 {} $out/bin/ \;
    runHook postInstall
  '';

  meta = {
    description = "Ruby version manager (release binary)";
    homepage = "https://github.com/spinel-coop/rv";
    platforms = builtins.attrNames sources;
    mainProgram = "rv";
  };
}
