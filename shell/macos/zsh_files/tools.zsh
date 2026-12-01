# ============================================================================
# 🔧 DEVELOPMENT & TOOLING
# ============================================================================

# Amazon Q pre block (keep at the top)
[[ -f "${HOME}/Library/Application Support/amazon-q/shell/zshrc.pre.zsh" ]] && builtin source "${HOME}/Library/Application Support/amazon-q/shell/zshrc.pre.zsh"

# ============================================================================
# 🎨 OH-MY-ZSH CONFIGURATION  
# ============================================================================

# Only load Oh My Zsh if it exists
if [[ -d "$HOME/.oh-my-zsh" ]]; then
    export ZSH="$HOME/.oh-my-zsh"

    # Fall back to a built-in theme if the custom one was never installed
    # (run scripts/setup_macos.sh to install it).
    if [[ -f "${ZSH_CUSTOM:-$ZSH/custom}/themes/pitch.zsh-theme" ]]; then
        ZSH_THEME="pitch"
    else
        ZSH_THEME="robbyrussell"
    fi

    # Plugins (keep minimal for performance) - only load if they exist
    plugins=(git)
    if [[ -d "$ZSH/custom/plugins/zsh-autosuggestions" ]]; then
        plugins+=(zsh-autosuggestions)
    fi

    # Load oh-my-zsh
    source $ZSH/oh-my-zsh.sh
else
    # Simple prompt if Oh My Zsh is not available
    export PS1="%~ %# "
fi

# ============================================================================
# 🔧 DEVELOPMENT ENVIRONMENT
# ============================================================================

# Homebrew (only if installed)
if [[ -f "/opt/homebrew/bin/brew" ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Node.js / NVM (lazy-loaded: sourcing nvm.sh costs ~0.1s per shell)
export NVM_DIR="$HOME/.nvm"
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    # Put the newest installed node on PATH directly so node/npm work immediately
    _nvm_default_bin=("$NVM_DIR"/versions/node/*(NOn[1]/N))
    [[ -n "$_nvm_default_bin" ]] && export PATH="$_nvm_default_bin/bin:$PATH"
    unset _nvm_default_bin

    _nvm_lazy_load() {
        unfunction nvm 2>/dev/null
        source "$NVM_DIR/nvm.sh"
        [[ -s "$NVM_DIR/bash_completion" ]] && source "$NVM_DIR/bash_completion"
    }
    nvm() { _nvm_lazy_load; nvm "$@"; }

    # Automatic node version switching: only loads nvm when a .nvmrc is found
    autoload -U add-zsh-hook
    load-nvmrc() {
        local dir="$PWD"
        while [[ "$dir" != "/" && ! -f "$dir/.nvmrc" ]]; do dir="${dir:h}"; done
        if [[ -f "$dir/.nvmrc" ]]; then
            (( $+functions[nvm_find_nvmrc] )) || _nvm_lazy_load
            nvm use && _NVMRC_ACTIVE=1
        elif [[ -n "$_NVMRC_ACTIVE" ]]; then
            nvm use default && unset _NVMRC_ACTIVE
        fi
    }
    add-zsh-hook chpwd load-nvmrc
    load-nvmrc
fi

# Python / Pyenv (only if installed)
if [[ -d "$HOME/.pyenv" ]]; then
    export PYENV_ROOT="$HOME/.pyenv"
    export PATH="$PYENV_ROOT/bin:$PATH"
    eval "$(pyenv init -)"
fi

# Go (only if installed)
if command -v go >/dev/null 2>&1; then
    export GOPATH=$HOME/go
    export PATH="$GOPATH/bin:$PATH"
fi

# ============================================================================
# 🔍 FZF SETTINGS - MINIMAL
# ============================================================================

# Load FZF if available
if [[ -f ~/.fzf.zsh ]]; then
    source ~/.fzf.zsh
elif command -v fzf >/dev/null 2>&1; then
    eval "$(fzf --zsh)" 2>/dev/null || true
fi 

# FZF configuration (only if FZF is available)
if command -v fzf >/dev/null 2>&1; then
    # Use ag if available, otherwise find
    if command -v ag >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND='ag --hidden --ignore .git -g ""'
        export FZF_CTRL_T_COMMAND='ag --hidden --ignore .git -g ""'
    else
        export FZF_DEFAULT_COMMAND='find . -type f 2>/dev/null'
        export FZF_CTRL_T_COMMAND='find . -type f 2>/dev/null'
    fi

    # Minimal fzf configuration — pitch palette (terminal/colors/pitch.md).
    # fzf.vim inherits these colors too.
    export FZF_DEFAULT_OPTS="
        --extended
        --height=90%
        --preview-window=noborder
        --reverse
        --border=rounded
        --prompt='> '
        --pointer='>'
        --marker='*'
        --tiebreak=index
        --color=fg:#a9b1d6,bg:-1,hl:#7aa2f7,fg+:#c0caf5:bold,bg+:-1,hl+:#7dcfff
        --color=info:#565f89,prompt:#7dcfff,pointer:#bb9af7,marker:#9ece6a,spinner:#bb9af7
        --color=header:#565f89,border:#2a2e42,label:#7aa2f7,query:#c0caf5,gutter:-1
        --color=separator:#2a2e42,scrollbar:#2a2e42,preview-border:#2a2e42
    "

    # Simple file preview
    export FZF_CTRL_T_OPTS="
        --preview 'bat --style=numbers --color=always {} 2>/dev/null || tree -C {} | head -200'
        --preview-window=right:60%:wrap
        --prompt='Files> '
        --header='Select File'
    "

    # Directory preview
    export FZF_ALT_C_OPTS="
        --preview 'tree -C {} | head -200'
        --preview-window=right:50%
        --prompt='Dirs> '
        --header='Change Directory'
    "

    # History search
    export FZF_CTRL_R_OPTS="
        --reverse
        --preview 'echo {}'
        --preview-window=down:3:hidden:wrap
        --bind='?:toggle-preview'
        --prompt='History> '
        --header='Command History'
    "
fi

# Tmux integration
export FZF_TMUX=1
export FZF_TMUX_OPTS='-p 80%,80%'

# ============================================================================
# 🗃️  ZOXIDE SETTINGS
# ============================================================================

# Only load zoxide if installed
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi
