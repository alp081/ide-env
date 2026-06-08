{ pkgs, ... }:
let
  rustToolchain = pkgs.rust-bin.stable.latest.default.override {
    extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
    targets = [ "wasm32-unknown-unknown" "x86_64-unknown-linux-musl" ];
  };
in
{
  home.packages = with pkgs; [
    rustToolchain
    bacon
    sccache
    mold
    cargo-watch
    cargo-edit
    cargo-nextest
    pkg-config
    openssl
    clang
    vscode-extensions.vadimcn.vscode-lldb
  ];

  home.sessionVariables = {
    RUSTC_WRAPPER = "${pkgs.sccache}/bin/sccache";
    CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER = "${pkgs.clang}/bin/clang";
    CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS =
      "-C link-arg=-fuse-ld=${pkgs.mold}/bin/mold";
    CODELLDB_PATH =
      "${pkgs.vscode-extensions.vadimcn.vscode-lldb}/share/vscode/extensions/vadimcn.vscode-lldb/adapter/codelldb";
  };
}
