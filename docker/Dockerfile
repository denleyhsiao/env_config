FROM alpine:3.22

ARG USERNAME=denley
ARG USER_UID=1000
ARG USER_GID=1000

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TERM=xterm-256color \
    SHELL=/bin/zsh

RUN apk add --no-cache \
      bash \
      ca-certificates \
      coreutils \
      curl \
      git \
      ncurses \
      openssh-client \
      procps \
      tmux \
      vim \
      zsh \
    && addgroup -g ${USER_GID} denley_config \
    && adduser -D -u ${USER_UID} -G denley_config -s /bin/zsh ${USERNAME}

USER ${USERNAME}
WORKDIR /home/${USERNAME}

# Copy dotfiles and vendored plugin managers
COPY --chown=${USERNAME}:denley_config config/antigen-zshrc /home/${USERNAME}/.zshrc
COPY --chown=${USERNAME}:denley_config config/vimrc /home/${USERNAME}/.vimrc
COPY --chown=${USERNAME}:denley_config config/gitconfig /home/${USERNAME}/.gitconfig
COPY --chown=${USERNAME}:denley_config config/gitignore_global /home/${USERNAME}/.gitignore_global
COPY --chown=${USERNAME}:denley_config config/tmux.conf /home/${USERNAME}/.tmux.conf
COPY --chown=${USERNAME}:denley_config third_party/antigen /home/${USERNAME}/.zsh/antigen
COPY --chown=${USERNAME}:denley_config third_party/vim-plug/plug.vim /home/${USERNAME}/.vim/autoload/plug.vim
COPY --chown=${USERNAME}:denley_config third_party/tpm /home/${USERNAME}/.tmux/plugins/tpm

# Pre-install zsh (antigen), vim (vim-plug), and tmux (tpm) plugins
RUN _ANTIGEN_INTERACTIVE=false zsh -c 'source /home/${USERNAME}/.zshrc' \
    && vim --not-a-term -u /home/${USERNAME}/.vimrc +'PlugInstall --sync' +qa </dev/null \
    && TMUX_PLUGIN_MANAGER_PATH=/home/${USERNAME}/.tmux/plugins/ /home/${USERNAME}/.tmux/plugins/tpm/bin/install_plugins \
    && mkdir -p /home/${USERNAME}/workspace

WORKDIR /home/${USERNAME}/workspace

CMD ["zsh"]
