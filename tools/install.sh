# Source of profile files; override to test a branch or local copy (curl accepts file://)
REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/luispoliveira/server-shell/master}"

# Install zsh
RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

# Install zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-autosuggestions "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-autosuggestions"

# Install zsh-syntax-highlighting
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting"

# Backup existing config
[ -f ~/.zshrc ] && cp ~/.zshrc ~/.zshrc-"$(date +%s)"

# Add custom config
curl -fsSL "$REPO_RAW/profile/.zshrc" > ~/.zshrc

# Add custom theme
curl -fsSL "$REPO_RAW/profile/luispoliveira.zsh-theme" > "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/luispoliveira.zsh-theme"
