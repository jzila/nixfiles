# Claude Code taken from Anthropic's release bucket instead of nixpkgs'
# claude-code.
#
# Anthropic ships a build most days. At the locked nixpkgs-unstable the package
# sits on 2.1.318 while the bucket is on 2.1.346. A release is one
# self-contained binary per platform, so fetch that and track the bucket
# directly.
#
# Bump with ./scripts/update-bin.sh claude-code-bin, which rewrites sources.json.
{
  lib,
  # makeBinaryWrapper compiles its wrapper, and the Linux binary needs the
  # stdenv's dynamic linker, so this needs a cc even though nothing is built.
  stdenv,
  fetchurl,
  makeBinaryWrapper,
  patchelf,
  versionCheckHook,
  writableTmpDirAsHomeHook,
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (stdenv.hostPlatform) system isLinux;
  source =
    sources.systems.${system}
      or (throw "claude-code-bin: no official Claude Code release build for ${system}");
in
stdenv.mkDerivation {
  pname = "claude-code-bin";
  version = sources.version;

  src = fetchurl { inherit (source) url hash; };

  # The download is the bare executable.
  dontUnpack = true;

  nativeBuildInputs = [ makeBinaryWrapper ] ++ lib.optionals isLinux [ patchelf ];

  # Only the interpreter is patched on Linux. The binary is a Bun executable
  # with its JavaScript appended after the ELF image, and autoPatchelfHook
  # corrupts that.
  #
  # The wrapper turns off claude's installation checks, which expect a copy
  # laid down by its own installer.
  installPhase = ''
    runHook preInstall

    install -Dm755 "$src" "$out/bin/claude"
    ${lib.optionalString isLinux ''
      patchelf --set-interpreter "$(cat "$NIX_CC/nix-support/dynamic-linker")" "$out/bin/claude"
    ''}
    wrapProgram "$out/bin/claude" --set DISABLE_INSTALLATION_CHECKS 1

    runHook postInstall
  '';

  # The binary carries Bun's payload, and on darwin its code signature.
  # Stripping would disturb both.
  dontStrip = true;

  nativeInstallCheckInputs = [
    versionCheckHook
    writableTmpDirAsHomeHook
  ];
  doInstallCheck = true;
  versionCheckKeepEnvironment = [ "HOME" ];
  versionCheckProgramArg = "--version";

  meta = {
    description = "Anthropic's agentic coding tool, from the official release build";
    homepage = "https://code.claude.com";
    changelog = "https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "claude";
    platforms = lib.attrNames sources.systems;
  };
}
