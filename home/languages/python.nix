{ pkgs, ... }:
{
  # Python is split between two needs:
  #   1. `pkgs.ansible` already vendors its own Python internally, but Ansible
  #      playbooks that delegate to localhost (or run on this host) still
  #      expect a `python3` on PATH. Without one, `ansible-playbook` fails
  #      with "python interpreter not found".
  #   2. We may end up editing .py files (utility scripts, Ansible filter
  #      plugins, etc.). The trio is the canonical 2024+ Python tooling:
  #      basedpyright for LSP, ruff for format/lint, uv for env management.
  home.packages = with pkgs; [
    python3
    basedpyright
    ruff
    uv
  ];
}
