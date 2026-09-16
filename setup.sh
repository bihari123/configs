#!/bin/bash
# Config Setup Script
# Symlinks every config in this repo into place. Safe to re-run: existing real
# files are moved aside to <name>.bak, existing symlinks are just repointed.
#
# Fresh machine:  git clone --recursive <repo> ~/configs && ~/configs/setup.sh

set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# link <repo-relative-source> <absolute-dest>
# Refuses to create a dangling link, so a config deleted from the repo fails
# loudly here instead of silently pointing nowhere.
link() {
    local src="$SCRIPT_DIR/$1" dest="$2"
    if [ ! -e "$src" ]; then
        echo -e "${RED}✗ missing in repo: $1${NC}" >&2
        return 1
    fi
    mkdir -p "$(dirname "$dest")"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        echo "  backing up $dest -> $dest.bak"
        rm -rf "$dest.bak"
        mv "$dest" "$dest.bak"
    fi
    ln -sfn "$src" "$dest"
    echo -e "${GREEN}✓${NC} $1 -> $dest"
}

echo -e "${GREEN}Setting up configurations...${NC}"

# Submodules (tmux + zellij plugins). No-op if cloned with --recursive.
if [ -f "$SCRIPT_DIR/.gitmodules" ]; then
    echo -e "${YELLOW}Fetching plugin submodules...${NC}"
    git -C "$SCRIPT_DIR" submodule update --init --recursive
fi

echo -e "${YELLOW}Shell...${NC}"
link bashrc         "$HOME/.bashrc"
link .bash_aliases  "$HOME/.bash_aliases"
link .inputrc       "$HOME/.inputrc"
link .gitconfig     "$HOME/.gitconfig"

echo -e "${YELLOW}Terminals...${NC}"
link alacritty/alacritty.toml "$HOME/.config/alacritty/alacritty.toml"
link kitty/kitty.conf         "$HOME/.config/kitty/kitty.conf"

echo -e "${YELLOW}Multiplexers...${NC}"
# tmux.conf loads the custom plugins straight from $HOME/configs/tmux/plugins
# (hardcoded, see tmux.conf:59-64), while TPM manages its own plugins under
# ~/.config/tmux/plugins. Those two sets are separate - do not link them together.
link tmux/tmux.conf "$HOME/.config/tmux/tmux.conf"
link tmux/scripts   "$HOME/.config/tmux/scripts"
# zellij's config and layouts point at flat ~/.config/zellij/plugins/<name>.wasm,
# but the repo keeps each plugin in its own submodule dir - so link the config
# pieces, then link each prebuilt .wasm into the flat layout zellij expects.
link zellij/config.kdl "$HOME/.config/zellij/config.kdl"
link zellij/layouts    "$HOME/.config/zellij/layouts"
link zellij/themes     "$HOME/.config/zellij/themes"
for plugin in status-bar tab-bar zj-tasks zj-pomodoro; do
    link "zellij/plugins/$plugin/$plugin.wasm" "$HOME/.config/zellij/plugins/$plugin.wasm"
done

echo -e "${YELLOW}Editor...${NC}"
link nvim "$HOME/.config/nvim"

echo -e "${YELLOW}Scripts...${NC}"
link bin "$HOME/bin"

if [ ! -d "$HOME/.config/tmux/plugins/tpm" ]; then
    echo -e "${YELLOW}Installing tmux plugin manager...${NC}"
    git clone --depth 1 https://github.com/tmux-plugins/tpm "$HOME/.config/tmux/plugins/tpm"
fi

echo -e "${GREEN}Setup complete!${NC}"
echo ""
echo "Next steps:"
echo "1. Reload your shell:  exec bash"
echo "2. In tmux, press 'prefix + I' to install plugins"
echo "3. Open nvim once to let lazy.nvim install plugins from lazy-lock.json"

# .gitconfig carries no [user] block on purpose (it is public). Without one,
# commits on this machine will fail.
if ! git config --get user.email >/dev/null 2>&1; then
    echo ""
    echo -e "${YELLOW}No git identity set. Run:${NC}"
    echo '  git config --global user.name  "Your Name"'
    echo '  git config --global user.email "you@example.com"'
fi
