# rv, the Ruby version manager, from its glibc release binary. rv installs Rubies for the libc it was built for,
# so the static musl build would install musl Rubies that cannot run on glibc Linux (SteamOS, Debian).
# autoPatchelfHook points the dynamic binary at Nix's glibc and libgcc_s.
# Update: change `version`, then copy each sha256 from the release's rv-<arch>-unknown-linux-gnu.tar.xz.sha256.
{ stdenv, fetchurl, lib, system, autoPatchelfHook }:

let
  version = "0.7.2";
  sources = {
    x86_64-linux = {
      arch = "x86_64";
      sha256 = "b8279cd38eef705af1b8b273b356ec0a478e6d1023e1e89883a7249f177fd3e0";
    };
    aarch64-linux = {
      arch = "aarch64";
      sha256 = "b24987bc65f04d0eeb84a6d184a2cee1d9669a87da3087ac8feabaa40ddfab8e";
    };
  };
  source = sources.${system};
in
stdenv.mkDerivation {
  pname = "rv";
  inherit version;

  src = fetchurl {
    url = "https://github.com/spinel-coop/rv/releases/download/v${version}/rv-${source.arch}-unknown-linux-gnu.tar.xz";
    inherit (source) sha256;
  };

  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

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
