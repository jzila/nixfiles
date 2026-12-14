# Codex taken from OpenAI's release archives instead of built from source like
# nixpkgs' codex.
#
# nixpkgs trails the tag: at the locked nixpkgs-unstable the package sits on
# 0.167.0 while upstream is on 0.177.1.
#
# This uses the codex-package-* archives rather than the bare codex-* ones.
# Only the package archive carries codex-package.json and the helpers it names.
# Codex canonicalizes its own path and reads that manifest from the parent of
# bin/, and its background server refuses to start without it, so the archive's
# layout has to land in $out unchanged.
#
# Bump with ./scripts/update-bin.sh codex-bin, which rewrites sources.json.
{
  lib,
  stdenvNoCC,
  fetchurl,
  versionCheckHook,
  writableTmpDirAsHomeHook,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (stdenvNoCC.hostPlatform) system;
  source =
    sources.systems.${system}
      or (throw "codex-bin: no official Codex release build for ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "codex-bin";
  version = sources.version;

  src = fetchurl { inherit (source) url hash; };

  # The archive has no leading directory, which the default unpackPhase has no
  # sourceRoot to settle on.
  dontUnpack = true;

  # The Linux builds are static-pie musl, so there is nothing to patch.
  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    tar -xzf "$src" -C "$out"

    runHook postInstall
  '';

  # The darwin binaries are signed, and stripping would break the signature.
  dontStrip = true;

  nativeInstallCheckInputs = [
    versionCheckHook
    writableTmpDirAsHomeHook
  ];
  doInstallCheck = true;
  versionCheckKeepEnvironment = [ "HOME" ];
  versionCheckProgramArg = "--version";

  meta = {
    description = "OpenAI's coding agent for the terminal, from the official release build";
    homepage = "https://github.com/openai/codex";
    changelog = "https://github.com/openai/codex/releases/tag/rust-v${sources.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "codex";
    platforms = lib.attrNames sources.systems;
  };
}
