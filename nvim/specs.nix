inputs:
{
  config,
  lib,
  pkgs,
  wlib,
  ...
}:
let
  # nixpkgs fetches mfussenegger's plugins from Codeberg, whose outages break every
  # build that includes them. Use the author's GitHub mirrors.
  fromGitHub =
    plugin: rev: hash:
    plugin.overrideAttrs {
      src = pkgs.fetchFromGitHub {
        owner = "mfussenegger";
        repo = plugin.pname;
        inherit rev hash;
      };
    };

  # nixpkgs builds rustaceanvim from its LuaRocks rock, whose busted specs spawn
  # rust-analyzer; that never finishes indexing in nix's darwin build sandbox, so
  # the plugin's build fails (flakily) on macOS. Note the specs run in the inner
  # lua package that vimPlugins.rustaceanvim wraps, not in the wrapper, so
  # overrideAttrs on the wrapper does not skip them. Build the plugin straight
  # from the upstream tag instead: it ships no test suite.
  vp = pkgs.vimPlugins.extend (
    _final: prev: {
      nvim-lint =
        fromGitHub prev.nvim-lint "232133d6aac0863e839abd81260c37da4c03f051"
          "sha256-wDdDK+a8Rw1MhWL066jmnuDvHoUXGtdSq61ngpZ4soU=";
      nvim-dap =
        fromGitHub prev.nvim-dap "844fb68fb8716fb85e68e133668f4f195ac7aa5f"
          "sha256-Niy5bMAILa6TGH3uNyni7HGoiMdW4Zv4jdq5422R4i0=";
      rustaceanvim = pkgs.vimUtils.buildVimPlugin {
        pname = "rustaceanvim";
        version = "9.2.2";
        src = pkgs.fetchFromGitHub {
          owner = "mrcjkb";
          repo = "rustaceanvim";
          tag = "v9.2.2";
          hash = "sha256-XHsx2/qoXOJ6mCwJnj6W/sqEqVffQ1xiBdjYTVrn/Pk=";
        };
        # neotest is an optional integration; checking its module would pull
        # neotest into the build for nothing.
        nvimRequireCheck = [ "rustaceanvim" ];
      };
    }
  );
  values = builtins.attrValues;
  inherit (builtins) mapAttrs;
  inherit (lib)
    mkOption
    optionals
    types
    ;
  inherit (config.nvim-lib) mkPlugin;
  full = config.profile != "minimal";
in
{
  options.profile = mkOption {
    type = types.enum [
      "full"
      "minimal"
      "test"
    ];
    default = "full";
    description = "Build profile controlling which specs are enabled";
  };
  config.info.cats = mapAttrs (_: v: v.enable) config.specs;

  # Neovim's Ruby remote-plugin host is enabled by default upstream, unlike perl and
  # neovide which ship with `nvim-host.enable = mkDefault false`. Nothing here uses it,
  # and leaving it on has a nasty side effect: wrapping the host forces its `gemdir`
  # default, `"${pkgs.path}/pkgs/applications/editors/neovim/ruby_provider"`, and
  # interpolating pkgs.path re-copies the whole nixpkgs tree into the store under a new
  # hash. `nix flake check` evaluates purely and so refuses to create that copy, failing
  # with `path '...-source' is not valid` on any machine whose store happens not to have
  # it already.
  config.hosts.ruby.nvim-host.enable = false;

  config.specs = {
    core = {
      enable = true;
      data = [
        vp.lze
        vp.lzextras
        vp.vim-sleuth
        vp.vim-repeat
        vp.vim-abolish
        {
          name = "catppuccin.nvim";
          data = vp.catppuccin-nvim;
        }
        {
          name = "fidget.nvim";
          data = vp.fidget-nvim;
        }
        {
          name = "mini.nvim";
          lazy = true;
          data = vp.mini-nvim;
        }
        {
          name = "snacks.nvim";
          lazy = true;
          data = vp.snacks-nvim;
        }
        {
          name = "blink.cmp";
          lazy = true;
          data = vp.blink-cmp;
        }
        {
          name = "auto-hlsearch.nvim";
          lazy = true;
          data = vp.auto-hlsearch-nvim;
        }
        {
          name = "vim-tmux-navigator";
          lazy = true;
          data = vp.vim-tmux-navigator;
        }
        {
          name = "oil.nvim";
          lazy = true;
          data = vp.oil-nvim;
        }
        {
          name = "nvim-surround";
          lazy = true;
          data = vp.nvim-surround;
        }
        {
          name = "tiny-code-action.nvim";
          lazy = true;
          data = mkPlugin "tiny-code-action.nvim" inputs."plugins-tiny-code-action-nvim";
        }
      ];
    };
    compile = {
      enable = full;
      data = mkPlugin "compile.nvim" inputs."plugins-compile-nvim";
    };
    editing = {
      enable = true;
      data = [
        vp.nvim-lint
        {
          name = "conform.nvim";
          data = vp.conform-nvim;
        }
        {
          name = "nvim-treesitter";
          lazy = true;
          data = vp.nvim-treesitter.withAllGrammars;
        }
        {
          name = "nvim-treesitter-context";
          lazy = true;
          data = vp.nvim-treesitter-context;
        }
        {
          name = "nvim-treesitter-textobjects";
          lazy = true;
          data = vp.nvim-treesitter-textobjects;
        }
      ];
    };
    snippets = {
      enable = true;
      lazy = true;
      data = values {
        inherit (vp)
          luasnip
          friendly-snippets
          ;
      };
    };
    lsp = {
      enable = full;
      data = [
        {
          name = "rustaceanvim";
          data = vp.rustaceanvim;
        }
        {
          name = "nvim-lspconfig";
          lazy = true;
          data = vp.nvim-lspconfig;
        }
        # {
        #   name = "inlay-hints";
        #   lazy = true;
        #   data = vp.inlay-hints-nvim;
        # }
      ];
    };
    ui = {
      enable = full;
      data = [
        {
          name = "tiny-inline-diagnostic.nvim";
          data = vp.tiny-inline-diagnostic-nvim;
        }
        {
          name = "todo-comments.nvim";
          lazy = true;
          data = vp.todo-comments-nvim;
        }
        {
          name = "nvim-ufo";
          lazy = true;
          data = vp.nvim-ufo;
        }
        {
          name = "statuscol.nvim";
          lazy = true;
          data = vp.statuscol-nvim;
        }
        {
          name = "promise-async";
          lazy = true;
          data = vp.promise-async;
        }
        {
          name = "render-markdown.nvim";
          lazy = true;
          data = vp.render-markdown-nvim;
        }
        {
          name = "quicker.nvim";
          lazy = true;
          data = vp.quicker-nvim;
        }
        {
          name = "golden-ratio";
          lazy = true;
          data = vp.golden-ratio;
        }
        {
          name = "eyeliner.nvim";
          lazy = true;
          data = vp.eyeliner-nvim;
        }
      ];
    };
    git = {
      enable = true;
      lazy = true;
      data = [
        vp.neogit
        {
          name = "gitsigns.nvim";
          data = vp.gitsigns-nvim;
        }
      ];
    };
    debuggers = {
      enable = full;
      lazy = true;
      data = [
        vp.nvim-dap
        vp.nvim-dap-go
        {
          name = "debugmaster.nvim";
          data = vp.debugmaster-nvim;
        }
      ];
    };
    extras = {
      enable = full;
      lazy = true;
      data = [
        {
          name = "lazydev.nvim";
          data = vp.lazydev-nvim;
        }
        {
          name = "orgmode";
          data = vp.orgmode;
        }
        {
          name = "go.nvim";
          data = vp.go-nvim;
        }
        {
          name = "direnv.vim";
          data = vp.direnv-vim;
        }
      ];
    };
  };

  config.runtimePkgs =
    (values {
      inherit (pkgs)
        universal-ctags
        ripgrep
        fd
        fzf
        jq
        yq
        tree-sitter
        ;
    })
    ++ optionals config.specs.compile.enable (values {
      inherit (pkgs)
        go
        cargo
        rustc
        zig
        clang
        nodejs
        pkl
        ;
    })
    ++ optionals config.specs.debuggers.enable (values {
      inherit (pkgs)
        # lldb
        gdb
        delve
        ;
    })
    ++ optionals config.specs.lsp.enable (values {
      inherit (pkgs)
        nil
        rust-analyzer
        gopls
        lua-language-server
        zls
        jdt-language-server
        superhtml
        clang-tools
        vscode-json-languageserver
        ;
      lspkl = inputs.lspkl.packages.${pkgs.stdenv.hostPlatform.system}.lspkl;
    })
    ++ optionals config.specs.editing.enable (values {
      inherit (pkgs)
        codespell
        stylua
        gofumpt
        rustfmt
        yamllint
        nixfmt
        conform
        ;
    })
    ++ optionals config.specs.git.enable (values {
      inherit (pkgs)
        lazygit
        ;
    });

}
