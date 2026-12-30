# Single source of truth for every non-flake pin in this repo.
#
# Flake inputs live in flake.nix (resolved in flake.lock). Everything fetched
# with fetchFromGitHub/fetchurl/fetchzip — package sources, kernel module
# sources, VS Code extensions, Obsidian plugins, herdr mods, DMS plugins — is
# pinned here as plain data. Package, module, and overlay files reference
# these entries instead of hard-coding revs and hashes, so "what is pinned"
# has exactly two homes: this file and flake.nix.
#
# Updating a pin: edit its entry here (rev/tag + hash, and version when the
# derivation uses one), then update any build-input hash coupled to it
# (vendorHash, cargoHash, pnpmDeps, fixed-output deps) — those stay next to
# their builder in packages/*.nix and change in the same commit.
#
# Entries are pure data: no pkgs, no fetch calls. Each carries exactly the
# fields its fetch needs plus a version when the consumer uses one.
{
  # ---------------------------------------------------------------------------
  # packages/ — source pins
  # ---------------------------------------------------------------------------

  # Upstream repacks this tarball in place (S3 etag v4, 2026-10-29); the
  # version-pinned URL means content drift is expected occasionally.
  atlas-cli = {
    url = "https://fastdl.mongodb.org/mongocli/mongodb-atlas-cli_1.60.2_linux_x86_64.tar.gz";
    hash = "sha256-IQjrSptBvKE4p3dvJwgvcYO7bwWD9o6rOwoxZirxI7w=";
    version = "1.60.2";
  };

  auggie = {
    url = "https://registry.npmjs.org/@augmentcode/auggie/-/auggie-1.3.1.tgz";
    hash = "sha256-9LJXAk1ByLEjl51As/n+xK1zQkvok6Y+aqEHtMXAuPE=";
    version = "1.3.1";
  };

  # Basalt's linux-arm64 release archive: the engine binary is prebuilt for
  # sm_121 (DGX Spark / GB10). The archive ships no Python environment for the
  # server; packages/basalt.nix builds one with Nix and stages it where
  # `basalt serve` looks.
  basalt = {
    url = "https://github.com/jesdga95/basalt/releases/download/v0.12.0/basalt-v0.12.0-linux-arm64.tar.gz";
    hash = "sha256-kKRfscJCxenNwf/laM2rELzAWgjZJQGssCC1P+U0EOQ=";
    version = "0.12.0";
  };

  cast-helper = {
    owner = "Conava";
    repo = "dux-cast";
    rev = "v0.4.0";
    hash = "sha256-qfSOh4sAaI3+7NSwH5FGZWiWC6ovWI0gv6UU009DCB8=";
    version = "0.4.0";
  };

  code42-aat = {
    url = "https://download-incydr.code42.com/installs/agent/aat/com/code42/agent/agent-launcher-ubuntu24_04/1.12.21.14/code42-aat_1.12.21-14%2Bubuntu2404_amd64.deb";
    hash = "sha256-0ttNnbt5+rNfk0J/Js8kyuQDgj2+izSvfxe3JIWlH24=";
    version = "1.12.21.14";
  };

  context7-mcp = {
    owner = "upstash";
    repo = "context7";
    rev = "3925157a3b3e931f5e8fc8538d2c6ba73568f2b8";
    hash = "sha256-dsZo5lDGQfokeCvJTFSiIi7aS8+AuO1b9ukg7fbYi2M=";
    version = "4.9.20";
  };

  critty = {
    owner = "crittylabs";
    repo = "critty";
    rev = "v4.4.0";
    hash = "sha256-SQlgHyKUf++njsXKdzLHRlPxR5i2+i6m2KadL9S/hBA=";
    version = "4.4.0";
  };

  doubletake = {
    owner = "omarroth";
    repo = "doubletake";
    rev = "3c768321b21e56b6a2581a498f1be56a98670e4d";
    hash = "sha256-X2fQQxiel4IYOGaRNG0cS6XwXAzZkJ72tu0q6hlHVhU=";
    version = "0.7.0";
  };

  # Fermion Research runtime: per-interpreter platform wheels, and this flake's
  # Python is 3.14, so packages/fermion.nix fetches the cp314 manylinux wheel.
  fermion-research = {
    url = "https://files.pythonhosted.org/packages/2f/7d/2394a5c1f53d91378826c5bbc27cfc85628a57216d5443d429dd25cc0be9/fermion_research-0.3.45-cp314-cp314-manylinux_2_28_x86_64.whl";
    hash = "sha256-mmzCbkNyAWgA7iKt2/hvWV7zQs0nbuJiS4wLW79di88=";
    version = "0.3.45";
  };

  # Community runner that fixes Legends of Runeterra under Riot Client v142+;
  # stock Proton breaks after the Oct 2026 client update.
  ge-proton-lor = {
    url = "https://github.com/Maksim-Nikolaev/legends-of-runeterra-linux/releases/download/GE-Proton9-27-LoR2/GE-Proton9-27-LoR2.tar.gz";
    hash = "sha256-QKcp+QIgQ9FJaiAuCTR+KT034XbfSADKNkKXkq/8Z8Y=";
  };

  # herdr-app and herdr-core vendor a Ghostty submodule compiled with Zig, so
  # their fetches need fetchSubmodules = true; that stays at the call site.
  herdr-app = {
    owner = "herdrdev";
    repo = "herdr-app";
    tag = "v0.1.21";
    hash = "sha256-u9E+FTT43D1nOgHU1htZbwM8xqe7VrI2iyqVLNSBNlc=";
    version = "0.1.21";
  };

  herdr-core = {
    owner = "herdrdev";
    repo = "herdr-core";
    tag = "v0.1.23";
    hash = "sha256-WIVxDba9IIr4sjIxJLrMcz2fAwVrvG6BWJgsSL6vJnM=";
    version = "0.1.23";
  };

  herdr-web-browser = {
    owner = "MattJColes";
    repo = "herdr-web-browser";
    rev = "v1.11.1";
    hash = "sha256-jggs2nH31/ZBrrLCLSqWYzfiP5nw/qq0xtP/mCKaQqs=";
    version = "1.11.1";
  };

  maskedemail-cli = {
    owner = "dvcrn";
    repo = "maskedemail-cli";
    rev = "1.0.1";
    hash = "sha256-xitG2Utnn6DH48yqISQ2B3i8JqCgNKCL5VXDX4WH8/A=";
    version = "1.0.1";
  };

  mcp-atlassian = {
    owner = "sooperset";
    repo = "mcp-atlassian";
    rev = "v0.25.2";
    hash = "sha256-fhLcIQlX762h15gEUJPVtEeFRiLaqu15vIlHx7YoWNM=";
    version = "0.25.2";
  };

  markdown-to-confluence = {
    url = "https://files.pythonhosted.org/packages/f9/4b/1b20d21f199c1c090540dae45a6985e77cf27c8fd61c89e30058826709ba/markdown_to_confluence-0.6.7-py3-none-any.whl";
    hash = "sha256-c2kVOmh5E1Gm/R04cTXtrs428VDhzSSz7wZmpmiChpM=";
    version = "0.6.7";
  };

  mongo-orchestration = {
    owner = "10gen";
    repo = "mongo-orchestration";
    rev = "0.11.1";
    hash = "sha256-6GxktOUTetJcpCpoWMgiUAH2+AJ5JAQm5hurJFptIXA=";
    version = "0.11.1";
  };

  narratrix = {
    owner = "vitorfdl";
    repo = "narratrix";
    rev = "1.0.1";
    hash = "sha256-i0Gh/7B/FxgIzj9BShE9cBPlpAtKS9MDSkQohJbV+kc=";
    version = "1.0.1";
  };

  ninfer = {
    owner = "Neroued";
    repo = "ninfer";
    rev = "06013e643f84b02ed73b3b01a21ff26dfb3aa224";
    hash = "sha256-TEIJzySdPwcaR8Fd0jvQD8DpAtOssAWeIyh2o2JajsM=";
    version = "unstable-2026-12-16";
  };

  # cuBLAS runtime for Fermion's GPU engine — Fermion's own pinned pip
  # dependency, since nixpkgs' cudaPackages.libcublas is a metadata-only stub.
  nvidia-cublas-cu12 = {
    url = "https://files.pythonhosted.org/packages/7b/ea/9b6c36aef90766eebb4763aded157039e797ae9789c9c216e960d1d3cd47/nvidia_cublas_cu12-12.9.3.13-py3-none-manylinux_2_27_x86_64.whl";
    hash = "sha256-19UQVfFhsxfHEF3arpDnHtoFkCYHT/75PPfN4ohr/nI=";
    version = "12.9.3.13";
  };

  oh-my-opencode-slim = {
    owner = "alvinunreal";
    repo = "oh-my-opencode-slim";
    rev = "v3.0.11";
    hash = "sha256-ZB31bHVdH/BO3p+N6aCe8yJEouS35zNtFSXqccMxN68=";
    version = "3.0.11";
  };

  opencode-keycloak-auth = {
    url = "https://registry.npmjs.org/opencode-keycloak-auth/-/opencode-keycloak-auth-1.0.0.tgz";
    hash = "sha256-0idWQvWL4fc6Mm1zzfCYB0NP8+NeLfdYxlVssc2QTp0=";
    version = "1.0.0";
  };

  # Pin the release tag so the vendored dependency tree matches the source.
  slackcli = {
    owner = "shaharia-lab";
    repo = "slackcli";
    rev = "v0.21.1";
    hash = "sha256-R3kC0AnLD2FZ/IYfVzkAEhKqlFI3BsVLXg1Jwi7TRwg=";
    version = "0.21.1";
  };

  # ---------------------------------------------------------------------------
  # modules/ — service, desktop, and hardware pins
  # ---------------------------------------------------------------------------

  # xone kernel module source (modules/hardware/xone). nixpkgs still packages
  # 0.5.8, whose headset.c calls snd_card_free_on_error() — removed in Linux
  # 7.4 (dlundqvist/xone#236, #273). Drop once the lock carries 0.6.x.
  xone = {
    owner = "dlundqvist";
    repo = "xone";
    tag = "v0.6.2";
    hash = "sha256-rBGXDXx3PkuN+qSsl/oWJrqsdaUtoxowxe4OB6w3hFw=";
    version = "0.6.2";
  };

  llama-cpp = {
    owner = "ggml-org";
    repo = "llama.cpp";
    rev = "b13559";
    hash = "sha256-iHnpjZ/IHmxClxeHTKOhWSZ2w+AC7hIegoDDlul0QB0=";
    version = "b13559";
  };

  # herdr desktop mods (modules/programs/herdr/app.nix)
  herdr-mod-jj = {
    owner = "sebcbi1";
    repo = "herdr-app-jj";
    rev = "1ffdc17f5f36b50f3ee502fadf5abf3f4742c1fd";
    hash = "sha256-WH5221VZXo6W1kLg390HQha26Y+Mzx9CQWK2QIxcG/c=";
  };

  herdr-mod-tab-host = {
    owner = "gadenbuie";
    repo = "herdr-mod-tab-host";
    rev = "e272a8238afe0d7c38e9091b95b3968f408fe57f";
    hash = "sha256-wu0PJBBSPVOuw8b/wRiohc41AMOefqx556Wwa6x+SV0=";
  };

  herdr-mod-ttt = {
    owner = "cha2maru";
    repo = "herdr-ttt";
    rev = "146ecb24ae5b86cba24cb2616e3336d176b9926c";
    hash = "sha256-mAuDH0WTocHDcNt4yTilEHBwYxIjDJmTK7aL+M9iK6o=";
  };

  herdwatch = {
    owner = "bryan-duarte";
    repo = "herdwatch";
    rev = "55730af1513f235f1abb37d7d2d5c8222f3dd16c";
    hash = "sha256-Zod8rNZuOKdRQFWyQEQhRmjtj0s86q7MNeBQTUjkcfE=";
  };

  herdr-mod-obsidian = {
    owner = "cunderw";
    repo = "herdr-obsidian";
    rev = "099878139ed7179180022214616d2ab59df52db0";
    hash = "sha256-wc4wkiCoLo4rehs3RW6Dr30I7k7bIzT1VaHxZnd6v0U=";
  };

  # DMS plugins for the dux shell (modules/desktop/shells/dux). The plugin's
  # subdirectory (path) is call-site config, not a pin.
  dux-plugin-cast = {
    owner = "Conava";
    repo = "dux-plugins";
    rev = "03540fae531fe5796455aa41b6c196a0a448eb87";
    hash = "sha256-TDqUVpnyil/K1ivdHsgt2nl2EAF+7iY71LbTB2yuvX0=";
  };

  dux-plugin-dank-kde-connect = {
    owner = "duxlabs-dev";
    repo = "dux-plugins";
    rev = "f1a7714d97cca1da09d08ab488499a8d8a23794c";
    hash = "sha256-xdrjkkaByuyUFypgMLKdKs+9y0RdzqI1JTeUnx1lqp4=";
  };

  dms-dankscale = {
    owner = "dwright134";
    repo = "dms-dankscale";
    rev = "d3f09cd4088809a9f28b016742befea2c1e1a8cc";
    hash = "sha256-2Jete3XOw0a8w2h+KE6cK4zTZPkNSeSHeOJ2MFJIi3o=";
  };

  dms-plugin-hass = {
    owner = "xxyangyoulin";
    repo = "dms-plugin-hass";
    rev = "0bd2f4cd96654d47686daa56d7edb71724b34164";
    hash = "sha256-sWxr/oM1XvvmUVzHLwhy7d4q+qXBKdvZ1Ccbs3gWgcA=";
  };

  dms-plugin-quick-capture = {
    owner = "hthienloc";
    repo = "dms-plugins";
    rev = "3575e11e9ba494548b901c11b999a1f3f5718996";
    hash = "sha256-InkZFdVnNB8Jg5KXPnml9PJmlMYUPBnB4FrnkKMkMWk=";
  };

  dms-warp-toggle = {
    owner = "ahmed-mekky";
    repo = "dms-warp-toggle";
    rev = "ba966c2e05999e8044019119c56169929db5f6ff";
    hash = "sha256-iUxNAG+jaBmMUILCyaqc4gOZ5iW9f4KGNdYaqvLHP8E=";
  };

  # Obsidian community plugins (modules/programs/obsidian/plugins). Each fetches
  # three release assets; hashes are keyed by asset.
  obsidian-plugins = {
    excalidraw = {
      owner = "zsviczian";
      repo = "obsidian-excalidraw-plugin";
      version = "2.30.2";
      hashes = {
        main = "sha256-Wfih77mbyWelyWWWmOwaKacxMytXgVhIMDjqwf1yAYw=";
        manifest = "sha256-hIfaQCJ4O0lLu3lx/3vJcOEpuK0NYPme9jyPPpSCehw=";
        css = "sha256-ewr5T7a5nQTW7LrpTOwBY3AjMlThC/F3T488LGlty5A=";
      };
    };

    file-ignore = {
      owner = "Feng6611";
      repo = "Obsidian-File-Ignore";
      version = "1.1.4";
      hashes = {
        main = "sha256-muw1gqwNc1s89Z+8w1o1Zl0uxR6FZaDT5UFWk/VU9JU=";
        manifest = "sha256-6xdHD6FNvubPG2ttdmJeOLE9qX5xkB5f6AEpIlDHtwA=";
        css = "sha256-zPIGGXJuqw9qAU92RSxDqHVB7F2a4KwxCWX3iD4WzIY=";
      };
    };

    folder-notes = {
      owner = "LostPaul";
      repo = "obsidian-folder-notes";
      version = "1.8.31";
      hashes = {
        main = "sha256-wrs8mFjXXidtujGGBoMDECBbckp7HEgXoeSW64pDiWg=";
        manifest = "sha256-YlErMhGxaQKXwqWwCRLQh/2i/9Se6c+djVeg9+L/86k=";
        css = "sha256-bXhm0ZLEgw636OODgw7X1rG/+0YyI7NLjnH7uiwbWRo=";
      };
    };

    terminal = {
      owner = "polyipseity";
      repo = "obsidian-terminal";
      version = "3.31.0";
      hashes = {
        main = "sha256-WuRo4+W9QcIEOebbujSkJ/NmZtcog9aHq+rMVqtA9O4=";
        manifest = "sha256-zX4drLhvE4Lx0nn5aPN7DD5190rFFPH9Sf65iPfoTnQ=";
        css = "sha256-7HuazkSEFXXNUWwSlEUg8OO6tc4NSo70+EGm0BDzJ20=";
      };
    };
  };

  # VSCodium extensions (modules/programs/vscodium/_lib.nix). Each entry is
  # passed straight to mkOpenVsixExtension / mkPinnedExtension. Open VSX is the
  # registry VSCodium installs from; publisher case must match exactly.
  vscodium-extensions = {
    visualjj = {
      publisher = "visualjj";
      name = "visualjj";
      version = "0.38.1";
      hash = "sha256-WXBVqOKrLrDB2T//Odjnr6OZtVly2bCaaom3WAJ6QxU=";
      arch = "linux-x64";
    };

    spek-vscode = {
      publisher = "kewang";
      name = "spek-vscode";
      version = "1.21.0";
      hash = "sha256-gDx8c5SH5jQ1WNcUqRFv7NMKZjwA3/tdA+srb1skGVM=";
    };

    kdl = {
      publisher = "v1hz";
      name = "kdl";
      version = "2.1.3";
      hash = "sha256-i5J4hXU3cOnFiPS+LZ0fIwwQo7hV0dueF0cPXUv25z0=";
    };

    tlaplus = {
      publisher = "tlaplus";
      name = "vscode-ide";
      version = "2026.12.270157";
      hash = "sha256-PpddV7VG5CuOg/ZalzujndIedQSZW/qDG3h8ygaavKY=";
    };

    nix-ide = {
      publisher = "jnoortheen";
      name = "nix-ide";
      version = "0.5.13";
      hash = "sha256-0pMMnYFX+Ghs42Tvfcv9QqwhrEhCjIa7+6xJ51Fa0Dk=";
    };

    rust-analyzer = {
      publisher = "rust-lang";
      name = "rust-analyzer";
      version = "0.4.3171";
      hash = "sha256-ZLwI0xPho/VS35iFRkq/S/1jV6Whn6Jh0LpF7UuA8hA=";
    };

    even-better-toml = {
      publisher = "tamasfe";
      name = "even-better-toml";
      version = "0.21.2";
      hash = "sha256-IbjWavQoXu4x4hpEkvkhqzbf/NhZpn8RFdKTAnRlCAg=";
    };

    go = {
      publisher = "golang";
      name = "go";
      version = "0.61.0";
      hash = "sha256-pW+mfmvxNeC3Aigp5cr/7mBfqdu3llazktlH+9w48Pk=";
    };

    python = {
      publisher = "ms-python";
      name = "python";
      version = "2026.15.2026121701";
      hash = "sha256-impEOpf3zX1iI/gvUFYZYIm6Gs/jaV8jAiTbBymW7eY=";
      arch = "linux-x64";
    };

    ruff = {
      publisher = "charliermarsh";
      name = "ruff";
      version = "2026.102.0";
      hash = "sha256-Emc52vWrB3c6jfCaogmI1AYLEmb4Em6fZXQPz05InlY=";
      arch = "linux-x64";
    };

    java = {
      publisher = "redhat";
      name = "java";
      version = "1.60.2026122508";
      hash = "sha256-kfMy5KjxQgfeBI4wMeDptvfn7kj3O2Mij6Qv4hzoXZc=";
    };

    vscode-bazel = {
      publisher = "bazelbuild";
      name = "vscode-bazel";
      version = "0.15.1";
      hash = "sha256-mV79c8jq8xU+Yesv7VH1xJQevORvLyYDYPPhTc6tmlI=";
    };

    terraform = {
      publisher = "hashicorp";
      name = "terraform";
      version = "2.40.1";
      hash = "sha256-AhR6jo9xNFG0H/tXgUikb/4B8CDb1C5bQJ932PsXmFs=";
    };
  };

  # ---------------------------------------------------------------------------
  # flake.nix — overlay pins
  # ---------------------------------------------------------------------------

  # evdi kernel module source (the evdi overlay in flake.nix). nixpkgs'
  # 1.15.1 fails to build against linux 7.4: kernel commit 6ccc5b5fc1
  # ("drm/fbdev: Move fbdev helpers into client library") removed
  # drm/drm_fb_helper.h, which evdi's evdi_drm_drv.h still includes.
  # Upstream fixed this on master (DisplayLink/evdi#602: 67dfbede +
  # 51748043) but has not tagged a release. Drop once nixpkgs ships evdi
  # with the 7.4 fix.
  evdi = {
    owner = "DisplayLink";
    repo = "evdi";
    rev = "bd30781170116687cc6bc8615231dc8a9ab74205";
    hash = "sha256-f0RYmDbF5wdCEcfaNuv+7SdrDmbFluSTRSM9hIRo1Lk=";
  };
}
