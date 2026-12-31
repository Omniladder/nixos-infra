# py packaging: Python with uv.
#
# Roles turn it on with my.packaging.py.enable = true.
#
# Libraries (FastAPI, Django, SQLAlchemy, ...) are not here. They belong to each project,
# pinned in its own pyproject.toml: `uv add fastapi`.
#
# No linters, formatters, type checkers or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.py;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.py.enable = lib.mkEnableOption "Python with uv";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.python3
      pkgs.uv # projects, virtualenvs, dependencies, Python versions
    ];

    # Prebuilt wheels (numpy, psycopg-binary, ...) expect standard Linux library paths, which
    # the Nix Python does not have. uv's own Python builds find them through nix-ld, so uv
    # always uses those (it downloads one on first use).
    programs.nix-ld.enable = true;
    environment.variables.UV_PYTHON_PREFERENCE = "only-managed";
  };
}
