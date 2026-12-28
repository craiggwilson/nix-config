{
  substrate.packages.mcp-atlassian =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      # fastmcp and mcp-atlassian require mcp < 2; nixpkgs 26.11 ships mcp 2.x,
      # which also trips fastmcp-slim's meta.broken (broken when mcp >= 2).
      # Older locks only have mcp 1.x (no mcp_1 alias), hence the fallback.
      python3Packages =
        (pkgs.python3.override {
          packageOverrides = _final: prev: { mcp = prev.mcp_1 or prev.mcp; };
        }).pkgs;

      # fastmcp's pytest suite (pytest-check-hook's pytestCheckPhase, ungated
      # by doCheck) fails in the build sandbox: an execnet import test exceeds
      # pytest-timeout's 50s and an oauth-proxy storage test asserts a stale
      # structure. 5786 tests pass and mcp-atlassian's stdio path touches
      # none of it; the hook's escape hatch skips the suite while
      # pythonImportsCheck still runs. Drop once nixpkgs carries a fix.
      fastmcp = python3Packages.fastmcp.overrideAttrs (_old: {
        dontUsePytestCheck = true;
      });

      markdown-to-confluence = python3Packages.buildPythonPackage rec {
        pname = "markdown-to-confluence";
        version = pins.markdown-to-confluence.version;
        format = "wheel";

        src = pkgs.fetchurl {
          url = pins.markdown-to-confluence.url;
          sha256 = pins.markdown-to-confluence.hash;
        };

        dependencies = [
          python3Packages.cattrs
          python3Packages.lxml
          python3Packages.markdown
          python3Packages.orjson
          python3Packages.pathspec
          python3Packages.pymdown-extensions
          python3Packages.pyyaml
          python3Packages.requests
          python3Packages.truststore
        ];

        doCheck = false;
        dontCheckRuntimeDeps = true;

        meta = with lib; {
          description = "Publish Markdown files to Confluence wiki";
          homepage = "https://github.com/hunyadi/md2conf";
          license = licenses.mit;
          platforms = platforms.all;
        };
      };
    in
    python3Packages.buildPythonApplication rec {
      pname = "mcp-atlassian";
      version = pins.mcp-atlassian.version;
      pyproject = true;

      src = pkgs.fetchFromGitHub {
        inherit (pins.mcp-atlassian) owner repo rev;
        sha256 = pins.mcp-atlassian.hash;
      };

      build-system = [
        python3Packages.hatchling
        python3Packages.uv-dynamic-versioning
      ];

      dependencies = [
        python3Packages.atlassian-python-api
        python3Packages.requests
        python3Packages.beautifulsoup4
        python3Packages.httpx
        python3Packages.mcp
        fastmcp
        python3Packages.fakeredis
        python3Packages.python-dotenv
        python3Packages.markdownify
        python3Packages.markdown
        markdown-to-confluence
        python3Packages.pydantic
        python3Packages.trio
        python3Packages.click
        python3Packages.uvicorn
        python3Packages.starlette
        python3Packages.urllib3
        python3Packages.thefuzz
        python3Packages.python-dateutil
        python3Packages.types-python-dateutil
        python3Packages.keyring
        python3Packages.cachetools
        python3Packages.unidecode
        python3Packages.truststore
      ];

      doCheck = false;
      dontCheckRuntimeDeps = true;

      meta = with lib; {
        mainProgram = pname;
        description = "MCP Atlassian integration for AI language models";
        homepage = "https://github.com/sooperset/mcp-atlassian";
        license = licenses.mit;
        platforms = platforms.all;
      };
    };
}
