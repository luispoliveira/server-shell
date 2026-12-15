# shellcheck shell=sh
# neovim: installed from the catalog (catalog.txt, a release as a tree); this links the
# whole ~/.config/nvim to profile/nvim, so an old init.vim goes to the backup with it.

configure_neovim() { link_file "$HOME/.config/nvim" "$ROOT/profile/nvim"; }

unconfigure_neovim() { restore "$HOME/.config/nvim"; }
