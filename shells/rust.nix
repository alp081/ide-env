{ pkgs }:
let
  toolchain = pkgs.rust-bin.stable.latest.default.override {
    extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
  };
in
pkgs.mkShell {
  packages = with pkgs; [
    toolchain
    bacon
    sccache
    mold
    cargo-nextest
    pkg-config
    openssl
  ];

  env = {
    RUSTC_WRAPPER = "${pkgs.sccache}/bin/sccache";
    CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER = "${pkgs.clang}/bin/clang";
    CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS =
      "-C link-arg=-fuse-ld=${pkgs.mold}/bin/mold";
  };
}
