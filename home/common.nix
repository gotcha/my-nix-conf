{
  tmuxContinuumBootOptions ? null,
}:
{
  inputs,
  config,
  pkgs,
  lib,
  ...
}:
let
  reloadzsh = pkgs.writeShellApplication {
    name = "reloadzsh";
    text = ''
      unset __NIX_DARWIN_SET_ENVIRONMENT_DONE; unset __HM_SESS_VARS_SOURCED; exec zsh
    '';
  };

  # Run the pinned Python MCP server through uvx: nixpkgs' MCP version is
  # incompatible with the server's dependency.
  astGrepMcp = pkgs.writeShellApplication {
    name = "ast-grep-mcp-server";
    runtimeInputs = [
      pkgs.uv
      pkgs.git
      pkgs.ast-grep
    ];
    text = ''
      export AST_GREP_PATH="${pkgs.ast-grep}/bin/ast-grep"
      exec uvx --from "git+https://github.com/ast-grep/ast-grep-mcp@149e20d47bb7125fb0c1451feea2f48a98742034" ast-grep-server "$@"
    '';
  };
in
{
  home.stateVersion = "23.05";

  # These commands, settings, and packages do not depend on the host OS.
  # OS applications, service lifetimes, and account paths belong to adapters.
  home.packages = with pkgs; [
    secretspec
    fd
    just
    btop
    fh
    gh
    tig
    jujutsu
    lazyjj
    claude-code
    bitcoind
    ast-grep
    astGrepMcp
    reloadzsh
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.goose-cli
  ];

  programs.home-manager.enable = true;

  programs.zsh = {
    enable = true;
    initContent = lib.mkOrder 1500 ''
      if [ -n "$REX_BIN_DIR" ]; then
        export PATH="$REX_BIN_DIR:$PATH"
      fi
      bindkey "^Xa" beginning-of-line
      # Private environment variables remain outside this repository.
      [[ -f ~/.config/zsh/private-env ]] && source ~/.config/zsh/private-env
      if command -v devenv >/dev/null 2>&1; then
        eval "$(devenv hook zsh)"
      fi
    '';
    autosuggestion.enable = true;
    dotDir = "${config.xdg.configHome}/zsh";
    syntaxHighlighting.enable = true;
    history.save = 2000000;
    historySubstringSearch.enable = true;
    sessionVariables.EDITOR = "nvim";
    plugins = [
      {
        name = "you-should-use";
        src = pkgs.fetchFromGitHub {
          owner = "MichaelAquilina";
          repo = "zsh-you-should-use";
          rev = "1f9cb008076d4f2011d5f814dfbcfbece94a99e0";
          sha256 = "sha256-lKs6DhG3x/oRA5AxnRT+odCZFenpS86wPnPqxLonV2E=";
        };
      }
      {
        name = "auto-notify";
        src = pkgs.fetchFromGitHub {
          owner = "MichaelAquilina";
          repo = "zsh-auto-notify";
          rev = "22b2c61ed18514b4002acc626d7f19aa7cb2e34c";
          sha256 = "sha256-x+6UPghRB64nxuhJcBaPQ1kPhsDx3HJv0TLJT5rjZpA=";
        };
      }
    ];
  };

  programs.git = {
    enable = true;
    settings = {
      alias = {
        co = "checkout";
        st = "status";
      };
      user.name = "Godefroid Chapelle";
      user.email = "gotcha@bubblenet.be";
      pull.rebase = true;
    };
  };

  programs.bat = {
    enable = true;
    config.theme = "Solarized (light)";
  };

  programs.jujutsu.enable = true;

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    vimAlias = true;
    withPython3 = false;
    withRuby = false;
    plugins = with pkgs.vimPlugins; [
      { plugin = vim-fugitive; }
      vim-vinegar
      vimelette
      bufexplorer
      telescope-nvim
      nvim-treesitter
      nvim-treesitter-textobjects
      vim-surround
      vim-commentary
      gitsigns-nvim
      lualine-nvim
      vim-obsession
      nvim-web-devicons
      avante-nvim
      which-key-nvim
    ];
    extraConfig = ''
      set autochdir
      set mouse=
      " for devicons
      set encoding=UTF-8
      let mapleader=","
      " fugitive
      nnoremap <leader>gs :G<cr>
      " bufexplorer
      nnoremap <leader>b :BufExplorer<cr>
      " for commentary
      autocmd FileType nix setlocal commentstring=#\ %s
      if exists("g:neovide")
        set guifont=Mononoki\ Nerd\ Font:h19
      endif
    '';
    initLua = "";
  };

  programs.eza.enable = true;
  programs.zoxide.enable = true;

  programs.sesh = {
    enable = true;
    enableTmuxIntegration = true;
    tmuxKey = "z";
  };

  programs.fzf = {
    enable = true;
    historyWidget.command = "";
    tmux.enableShellIntegration = true;
  };

  programs.tmux = {
    enable = true;
    baseIndex = 1;
    prefix = "C-a";
    extraConfig = ''
      bind-key C-a send-key C-a
      bind c new-window -c "#{pane_current_path}"
      bind r source-file ~/.config/tmux/tmux.conf\; display "Reloaded"
    '';
    plugins = with pkgs.tmuxPlugins; [
      sessionist
      {
        plugin = resurrect;
        extraConfig = ''
          set -g @resurrect-processes 'vim nvim'
          set -g @resurrect-strategy-vim 'session'
          set -g @resurrect-strategy-nvim 'session'
        '';
      }
      {
        plugin = continuum;
        extraConfig = ''
          set -g @continuum-restore 'on'
          ${lib.optionalString (tmuxContinuumBootOptions != null) ''
            set -g @continuum-boot 'on'
            set -g @continuum-boot-options '${tmuxContinuumBootOptions}'
          ''}
          set -g @continuum-save-interval '5'
        '';
      }
    ];
  };

  programs.zellij = {
    enable = true;
    enableZshIntegration = false;
    settings = {
      mouse_mode = false;
      pane_frames = false;
      keybinds = {
        tmux.bind = {
          _args = [ "Ctrl a" ];
          Write = 2;
          SwitchToMode = "Normal";
        };
        shared_except = {
          _args = [
            "tmux"
            "locked"
          ];
          bind = {
            _args = [ "Ctrl a" ];
            SwitchToMode = "Tmux";
          };
        };
      };
    };
  };

  programs.mcfly = {
    enable = false;
    enableZshIntegration = false;
  };

  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.ripgrep.enable = true;
  programs.git-credential-oauth.enable = true;

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      format = lib.concatStrings [ "$all$directory$character" ];
      scan_timeout = 10;
      character = {
        success_symbol = "[➜](bold green)";
        error_symbol = "[➜](bold red)";
      };
      directory = {
        truncation_length = 8;
        truncation_symbol = "…/";
        truncate_to_repo = false;
      };
    };
  };

  xdg.enable = true;
}
