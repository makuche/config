{
  config,
  pkgs,
  lib,
  nixpkgs-terraform,
  nixpkgs-dotnet,
  extras,
  ...
}: let
  pkgs-terraform = import nixpkgs-terraform {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };
  pkgs-dotnet = import nixpkgs-dotnet {
    system = pkgs.stdenv.hostPlatform.system;
  };
  tmux-sessionizer = pkgs.writeShellScriptBin "tmux-sessionizer" (builtins.readFile ../../assets/tmux-sessionizer);
  tmux-vpn-status = pkgs.writeShellScriptBin "tmux-vpn-status" (builtins.readFile ../../assets/tmux-vpn-status);

  # BSD (macOS) and GNU (Linux) userland spell these differently
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  mtimeDay =
    if isDarwin
    then "stat -f '%Sm' -t '%j'"
    else "date +'%j' -r";
  base64Decode =
    if isDarwin
    then "-D"
    else "-d";

  # Only macOS starts tmux on its own: a Linux shell is reached from a Mac terminal that
  # already runs a multiplexer. Revisit when a Linux host gets its own terminal.
  tmuxAutoAttach = lib.optionalString isDarwin ''
    # re-attach or start tmux session on new shell (not within Rex)
    if [[ -z "$TMUX" && -z "$REX_SESSION" ]]; then
      tmux attach -t main 2>/dev/null || tmux new -s main
    fi
  '';
in {
  imports = [
    "${extras}/home.nix"
    ./darwin.nix
    ./linux.nix
  ];

  home.stateVersion = "24.05";

  home.sessionVariables = {
    LANG = "en_US.UTF-8";
    LC_ALL = "en_US.UTF-8";
  };

  # common packages across all hosts
  home.packages = with pkgs; [
    # ===== Development =====
    alejandra # Nix formatter
    btop # Resource manager
    htop # Resource manager
    bun # For JavaScript projects
    cargo # Rust package manager
    go # Go programming language
    nh
    flameshot # Screenshot tool (brew cask disabled 2026-09-01, fails Gatekeeper)

    # LaTeX - Document preparation system
    (texliveBasic.withPackages (ps:
      with ps; [
        latexmk
        collection-latex
        collection-latexextra
        collection-fontsrecommended
        titlesec
        fontawesome5
      ]))

    # .NET SDK - pinned to avoid building from source on unstable
    # Bump with: nix flake update nixpkgs-dotnet
    (with pkgs-dotnet.dotnetCorePackages;
      pkgs-dotnet.dotnetCorePackages.combinePackages [
        sdk_10_0
        sdk_9_0
        sdk_8_0
      ])

    lua
    luarocks
    httpie # CLI http client
    hyperfine # benchmarking tool, use via hyperfine "COMMAND"
    imhex # hex viewer
    jdk17 # Java Development Kit
    # kcat # Kafka command line tool — temporarily disabled: libserdes 8.1.0 fails to build against avro-c++ 1.12.0 (fmt::format) after the flake bump
    gh # GitHub CLI
    kubectl
    kubectx # kubectx + kubens: fast context/namespace switching (fzf picker)
    kubernetes-helm # Kubernetes package manager (`helm`)
    lua-language-server
    kompose # translate docker-compose to manifests
    maven # Java project management
    nodejs_24 # JavaScript runtime (for LSPs)
    nixd # Nix Language Server
    nushell # nice for formatted outputs
    python312 # Python interpreter
    python312Packages.ipython # Better interpreter
    sqlite # Embedded database
    tracy # profiler
    pkgs-terraform.terraform # infrastructure (pinned: nix flake update nixpkgs-terraform)
    tree-sitter # Parser generator toolkit
    uv # Python package manager
    yarn

    # ===== CLI Tools =====
    bat # Modern cat with syntax highlighting
    delta # nicer diff tool
    dua # Interactive disk usage analyzer, use via `dua i` for interactive use
    dust
    diff-so-fancy
    eza # Modern ls replacement
    fd # find alternative
    fzf # Fuzzy finder
    # python3Packages.grip # markdown preview, use via `grip README.md`
    # lazydocker
    mcfly # Intelligent command history
    mpv
    ripgrep # Ultra-fast grep
    ripgrep-all # ripgrep for pdfs etc.
    tmux # Terminal multiplexer
    tokei # Code statistics
    tree # Directory structure viewer
    xh # http tool
    wiki-tui # wikipedia in text interface
    zoxide # Smart directory navigation

    # ===== File Management =====
    # ffmpeg # stream audio and video
    # p7zip # unzip z7 files
    # pdftk # Process PDFs
    # ranger # Terminal file manager
    # rclone # cloud file sync
    # xz # Compression utilities

    # ===== Text Processing =====
    jq # JSON processor
    yq # yaml processor
    # neovim # Modern Vim fork (with plugins)

    # ===== Security =====
    gnupg # Encryption toolkit
    git-crypt # Encrypt files in git repo
    trufflehog # Detect token leakage

    # ===== Networking =====
    arp-scan # ARP packet scanner
    nmap # Network exploration
    wget # File downloader

    # Custom Scripts
    tmux-sessionizer
    tmux-vpn-status
  ];

  home.file.".ideavimrc".source = ../../assets/.ideavimrc;
  home.file.".config/btop/btop.conf".source = ../../assets/btop.conf;
  home.file.".config/tmux/tmux.conf".source = ../../assets/tmux.conf;
  # home.file.".config/ghostty/config".source = ../../ghostty/config;
  home.file.".config/ghostty/config".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/git/config/ghostty/config";
  home.file.".config/nvim".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/git/config/nvim";
  home.file.".config/rex/init.lua".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/git/config/rex/init.lua";

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    # Adopt the new (26.05) defaults: no python3/ruby provider in the wrapper.
    # Nothing in nvim/ uses remote plugins (dap-python uses Mason's debugpy venv).
    withPython3 = false;
    withRuby = false;
    # Don't write ~/.config/nvim/init.lua; that path is an out-of-store symlink
    # to the repo (see home.file.".config/nvim" above). Load the generated
    # provider config via wrapper args instead.
    sideloadInitLua = true;
  };

  # common program configurations
  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.git = {
    enable = true;
    signing = {
      signByDefault = true;
    };
    settings = {
      user = {
        name = "Manuel Kuchelmeister";
        email = "makuche-github@pm.me";
      };
      column = {
        ui = "auto";
      };
      branch = {
        sort = "-committerdate";
      };
      tag = {
        gpgsign = true;
        sort = "version:refname";
      };
      init = {
        defaultBranch = "main";
      };
      diff = {
        algorithm = "histogram";
        colorMoved = "plain";
        mnemonicPrefix = true;
        renames = true;
      };
      push = {
        default = "simple";
        autoSetupRemote = true;
        followTags = true;
      };
      fetch = {
        prune = true;
        pruneTags = true;
        all = true;
      };
      help = {
        autocorrect = "prompt";
      };
      commit = {
        gpgsign = true;
        verbose = true;
      };
      rerere = {
        enabled = true;
        autoupdate = true;
      };
      core = {
        excludesfile = "~/.gitignore"; #TODO: Add this to the config repo
        longpaths = true;
        autocrlf = "input";
      };
      rebase = {
        autoSquash = true;
        autoStash = true;
        updateRefs = true;
      };
      merge = {
        conflictstyle = "zdiff3";
      };
      log = {
        date = "iso";
      };
      pager = {
        diff = "delta";
        log = "delta";
        reflog = "delta";
        show = "delta";
      };
      interactive = {
        diffFilter = "delta --color-only --features=interactive";
      };
      delta = {
        line-numbers = true;
        side-by-side = true;
        navigate = true;
        light = false;
      };
      alias = {
        # Delta diffs
        d = "diff";
        ds = "diff --staged";
        dh = "diff HEAD";

        # File history with diffs
        file-history = "log --follow -p --";

        # Useful shortcuts
        tree = "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
        files = "diff --name-only";
        stat = "diff --stat";
      };
    };
  };
  programs.lazygit = {
    enable = true;
    settings = {
      git = {
        diffRenderers = [
          {
            command = "delta --color-only --dark --paging=never";
            type = "stdinFilter";
          }
        ];
        pull = {
          mode = "merge";
        };
        autoFetch = true;
        fetchAll = true;
      };
      customCommands = [
        {
          key = "t";
          context = "global";
          description = "Force fetch all tags";
          command = "git fetch --tags --force";
          loadingText = "Fetching tags...";
        }
      ];
    };
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = true;
      command_timeout = 1300;
      scan_timeout = 50;
      # explicit module list (no $all): line 1 = context info, line 2 = prompt
      format = "$nix_shell$nodejs$lua$golang$rust$php$python$dotnet$java$kubernetes$git_branch$git_commit$git_state$line_break$username$hostname$directory$status$character";
      # right-aligned on the input line
      right_format = "$cmd_duration";
      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
      };
      # show duration of commands slower than 300ms
      cmd_duration = {
        min_time = 300;
        format = "[$duration](yellow)";
        show_milliseconds = true; # otherwise <1s renders as "0s"
      };
      # show the numeric exit code of failed commands
      status = {
        disabled = false;
        format = "[$status]($style) ";
      };
      # drop the default "on " prefix
      git_branch.format = "[$symbol$branch(:$remote_branch)]($style) ";
      # disabled by default upstream; shows current context (and namespace) always
      kubernetes = {
        disabled = false;
        # drop the default trailing " in " (meant to precede $directory)
        format = "[$symbol$context( \\($namespace\\))]($style) ";
      };
    };
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    # OrbStack appends this to ~/.zprofile on install -> let home-manager manage the file
    profileExtra = ''
      source ~/.orbstack/shell/init.zsh 2>/dev/null || :
    '';
    autocd = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    # use cached compinit (-C skips compaudit security check, regenerate dump once daily)
    completionInit = ''
      autoload -Uz compinit
      if [[ -f "$HOME/.zcompdump" && $(date +'%j') == $(${mtimeDay} "$HOME/.zcompdump") ]]; then
        compinit -C
      else
        compinit
      fi
    '';
    # Common shell history settings
    history = {
      size = 50000;
      save = 50000;
      path = "$HOME/.zsh_history";
      extended = true;
      ignoreDups = true;
      share = true;
      expireDuplicatesFirst = true;
      ignoreSpace = true;
      ignorePatterns = ["rm *" "pkill *" "kill *" "history"];
    };

    # Common initialization
    initContent = ''
      ulimit -n 10240 # raise open file limit — without this, `nix flake update` fails with "Too many open files"
      eval "$(mcfly init zsh)"
      export PATH="/run/current-system/sw/bin:$PATH" # required to use Nix Determinate System Installer
      export PATH="${config.home.homeDirectory}/.bun/bin:$PATH" # enable usage of bun installed packages
      export PATH="${config.home.homeDirectory}/.local/bin:$PATH"
      export DOTNET_ROOT="$HOME/.dotnet"
      export PATH="$HOME/.dotnet:$PATH"
      export MCFLY_FUZZY=true
      export MCFLY_RESULTS=50
      export MCFLY_INTERFACE_VIEW=BOTTOM
      export MCFLY_DISABLE_WELCOME=true
      bindkey '^R' mcfly-history-widget
      export MCFLY_KEY_SCHEME=vim
      # EXTENDED_HISTORY etc. come from the history = {...} block above
      setopt HIST_FIND_NO_DUPS
      setopt HIST_REDUCE_BLANKS
      setopt HIST_VERIFY
      ll() { eza -lahF "$@" }
      obsedit() {
        local file="$1"
        local scratch=$(mktemp -d)
        ln -s "$(realpath "$file")" "$scratch/"
        (cd "$scratch" && claude)
        rm -rf "$scratch"
      }
      jwt() {
        local part b64 parts=("''${(@s:.:)1}")
        for part in $parts[1,2]; do
          b64=''${''${part//-/+}//_//}
          while (( ''${#b64} % 4 )); do b64+='='; done
          base64 ${base64Decode} <<< "$b64" | jq .
        done
      }
      export EDITOR=nvim

      ${tmuxAutoAttach}
      # zoxide must be initialized last so its `cd` hook isn't shadowed
      eval "$(zoxide init zsh)"
    '';

    shellAliases = {
      ls = "eza";
      l = "eza -lahF";
      vim = "nvim";
      nvim-dev = "NVIM_APPNAME=nvim-dev nvim";
      lg = "lazygit";
      ports = "lsof -iTCP -sTCP:LISTEN -n -P";
      k = "kubectl";
      kx = "kubectx"; # no args = fzf picker, `kx -` = previous context
      kns = "kubens"; # same, for namespaces
      ghostty = "/Applications/Ghostty.app/Contents/MacOS/ghostty";
      chat = "open -na 'Brave Browser' --args --app='https://claude.ai'";
      mail = "open -na 'Brave Browser' --args --app='https://mail.proton.me'";
      draw = "open -na 'Brave Browser' --args --app='https://app.diagrams.net'";
      cpall = "f(){ o=$(find \"\${1:-.}\" -type f | sort | while read l; do echo \"=== $l ===\"; cat \"$l\"; echo; done); echo \"$o\"|pbcopy; w=$(echo \"$o\"|wc -w|tr -d \" \"); c=$(echo \"$o\"|wc -c|tr -d \" \"); t=$((c/4)); [ $t -ge 1000000 ] && tk=\"$((t/1000))K\" || { [ $t -ge 1000 ] && tk=\"\${t%???}K\" || tk=\"$t\"; }; echo \"Copied. \${w} words, ~\${tk} tokens\"; }; f";
      rain = "open -na 'Brave Browser' --args --app='https://www.meteoswiss.admin.ch/services-and-publications/applications/precipitation.html'";
      stand = "nix run ~/git/idasen-desk#stand";
      sit = "nix run ~/git/idasen-desk#sit";
    };
  };

  programs.k9s = {
    enable = true;
    settings = {
      k9s = {
        ui = {
          crumbsless = true;
          enableMouse = false;
          headless = true;
          logoless = true;
        };
        maxConnRetry = 5;
        noExitOnCtrlC = true;
        logger = {
          buffer = 5000;
          fullScreenLogs = false;
          showTime = false;
          sinceSeconds = 60;
          tail = 100;
          textWrap = false;
        };
        thresholds = {
          cpu = {
            critical = 90;
            warn = 75;
          };
          memory = {
            critical = 90;
            warn = 75;
          };
        };
        body.bgColor = "default";
      };
    };
    plugins = {
      externalsecret-sync = {
        shortCut = "Ctrl-O";
        description = "Force Sync";
        scopes = ["externalsecret"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          "kubectl annotate es $NAME -n $NAMESPACE force-sync=$(date +%s) --overwrite"
        ];
      };
      scaledobject-scaleto-zero = {
        shortCut = "Ctrl-O";
        description = "Toggle Scale to Zero";
        scopes = ["scaledobject"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            if [ -z "$(kubectl get scaledobjects.keda.sh $NAME -n $NAMESPACE -o jsonpath='{.metadata.annotations.autoscaling\.keda\.sh/paused-replicas}')" ];
            then
              kubectl annotate scaledobjects.keda.sh $NAME -n $NAMESPACE autoscaling.keda.sh/paused-replicas=0 --overwrite
            else
              kubectl annotate scaledobjects.keda.sh $NAME -n $NAMESPACE autoscaling.keda.sh/paused-replicas-
            fi
          ''
        ];
      };
      scaledjob-scaleto-zero = {
        shortCut = "Ctrl-O";
        description = "Toggle Scale to Zero";
        scopes = ["scaledjob"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            if [ -z "$(kubectl get scaledjob $NAME -n $NAMESPACE -o jsonpath='{.metadata.annotations.autoscaling\.keda\.sh/paused}')" ];
            then
              kubectl annotate scaledjob $NAME -n $NAMESPACE autoscaling.keda.sh/paused=true --overwrite
            else
              kubectl annotate scaledjob $NAME -n $NAMESPACE autoscaling.keda.sh/paused-
            fi
          ''
        ];
      };
      disable-cronjob = {
        shortCut = "Ctrl-N";
        description = "never run (31 Feb)";
        scopes = ["cj"];
        command = "kubectl";
        background = false;
        confirm = true;
        args = [
          "patch"
          "cronjob"
          "$NAME"
          "-n"
          "$NAMESPACE"
          "-p"
          ''{"spec" : {"schedule" : "0 0 31 2 *"}}''
        ];
      };
      goto-datadog-logs = {
        shortCut = "Shift-L"; # Ctrl-L is grabbed by tmux pane navigation
        description = "Goto Datadog Logs";
        scopes = ["po"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''open "https://app.datadoghq.eu/logs?query=pod_name%3A$NAME"''
        ];
      };
      goto-datadog-service-logs = {
        shortCut = "Ctrl-O";
        description = "Goto Datadog Service Logs";
        scopes = ["po"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get po $NAME -n $NAMESPACE -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get po $NAME -n $NAMESPACE -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            open "https://app.datadoghq.eu/logs?query=service%3A$svc%20env%3A$env"
          ''
        ];
      };
      goto-datadog-workload = {
        shortCut = "Shift-D";
        description = "Goto Datadog Workload Dashboard";
        scopes = ["deploy"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            from=$(( ($(date +%s) - 86400) * 1000 ))
            open "https://app.datadoghq.eu/dashboard/gmz-btf-98i?tpl_var_cluster%5B0%5D=''${ctx%-k8s001}&tpl_var_namespace%5B0%5D=$NAMESPACE&tpl_var_deployment%5B0%5D=$NAME&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-events = {
        shortCut = "Shift-E";
        description = "Goto Datadog K8s Events";
        scopes = ["deploy"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            from=$(( ($(date +%s) - 86400) * 1000 ))
            open "https://app.datadoghq.eu/event/explorer?query=source%3Akubernetes%20kube_cluster_name%3A''${ctx%-k8s001}%20kube_deployment%3A$NAME&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-apm = {
        shortCut = "Shift-T";
        description = "Goto Datadog APM Service";
        scopes = ["po"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get po $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get po $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            open "https://app.datadoghq.eu/apm/entity/service%3A$svc?env=$env"
          ''
        ];
      };
      goto-datadog-network = {
        shortCut = "Shift-W";
        description = "Goto Datadog Network Traffic";
        scopes = ["po"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get po $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get po $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            open "https://app.datadoghq.eu/network?srcQ=service%3A$svc%20env%3A$env&srcG=tag_source_service&destG=tag_dest_service"
          ''
        ];
      };
      goto-datadog-explorer = {
        shortCut = "Shift-X";
        description = "Goto Datadog K8s Explorer";
        scopes = ["deploy"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            open "https://app.datadoghq.eu/orchestration/explorer/deployment?query=kube_cluster_name%3A''${ctx%-k8s001}%20kube_namespace%3A$NAMESPACE%20kube_deployment%3A$NAME"
          ''
        ];
      };
      goto-datadog-job-logs = {
        shortCut = "Shift-L";
        description = "Goto Datadog Logs";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            start=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.status.startTime}')
            from=$(( ($(${pkgs.coreutils}/bin/date -d "$start" +%s) - 60) * 1000 ))
            open "https://app.datadoghq.eu/logs?query=kube_cluster_name%3A''${ctx%-k8s001}%20kube_job%3A$NAME&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-job-service-logs = {
        shortCut = "Ctrl-O";
        description = "Goto Datadog Service Logs";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            start=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.status.startTime}')
            from=$(( ($(${pkgs.coreutils}/bin/date -d "$start" +%s) - 60) * 1000 ))
            open "https://app.datadoghq.eu/logs?query=service%3A$svc%20env%3A$env&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-job-workload = {
        shortCut = "Shift-D";
        description = "Goto Datadog Workload Dashboard";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            start=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.status.startTime}')
            from=$(( ($(${pkgs.coreutils}/bin/date -d "$start" +%s) - 60) * 1000 ))
            open "https://app.datadoghq.eu/dashboard/gmz-btf-98i?tpl_var_cluster%5B0%5D=''${ctx%-k8s001}&tpl_var_namespace%5B0%5D=$NAMESPACE&tpl_var_job%5B0%5D=$NAME&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-job-events = {
        shortCut = "Shift-E";
        description = "Goto Datadog K8s Events";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            start=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.status.startTime}')
            from=$(( ($(${pkgs.coreutils}/bin/date -d "$start" +%s) - 60) * 1000 ))
            open "https://app.datadoghq.eu/event/explorer?query=source%3Akubernetes%20kube_cluster_name%3A''${ctx%-k8s001}%20kube_job%3A$NAME&from_ts=$from&to_ts=$(date +%s)000&live=true"
          ''
        ];
      };
      goto-datadog-job-apm = {
        shortCut = "Shift-T";
        description = "Goto Datadog APM Service";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            open "https://app.datadoghq.eu/apm/entity/service%3A$svc?env=$env"
          ''
        ];
      };
      goto-datadog-job-network = {
        shortCut = "Shift-W";
        description = "Goto Datadog Network Traffic";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            svc=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/service}')
            env=$(kubectl get job $NAME -n $NAMESPACE --context $CONTEXT -o jsonpath='{.metadata.labels.tags\.datadoghq\.com/env}')
            open "https://app.datadoghq.eu/network?srcQ=service%3A$svc%20env%3A$env&srcG=tag_source_service&destG=tag_dest_service"
          ''
        ];
      };
      goto-datadog-job-explorer = {
        shortCut = "Shift-X";
        description = "Goto Datadog K8s Explorer";
        scopes = ["job"];
        command = "bash";
        background = false;
        confirm = true;
        args = [
          "-c"
          ''
            ctx=$CONTEXT
            open "https://app.datadoghq.eu/orchestration/explorer/job?query=kube_cluster_name%3A''${ctx%-k8s001}%20kube_namespace%3A$NAMESPACE%20kube_job%3A$NAME"
          ''
        ];
      };
    };
  };

  programs.yazi = {
    enable = true;
    # generates the cd-on-exit wrapper function (replaces a hand-rolled y())
    shellWrapperName = "y";
    plugins = {
      git = pkgs.yaziPlugins.git;
    };
    initLua = ''
      require("git"):setup()
    '';
    settings = {
      mgr = {
        ratio = [1 2 5];
        sort_by = "natural";
        linemode = "size";
      };
    };
  };

  programs.keychain = {
    enable = true;
    enableZshIntegration = true;
    keys = ["id_ed25519"];
  };
}
