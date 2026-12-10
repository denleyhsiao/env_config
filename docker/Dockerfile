ARG BASE_IMAGE=alpine:3.22
FROM ${BASE_IMAGE}

ARG USERNAME=denley
ARG USER_UID=1000
ARG USER_GID=1000
ARG ALPINE_MIRROR=""

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TERM=xterm-256color \
    SHELL=/bin/zsh \
    TZ=Asia/Shanghai

RUN if [ -n "${ALPINE_MIRROR}" ]; then \
      mirror="${ALPINE_MIRROR#http://}"; \
      mirror="${mirror#https://}"; \
      mirror="${mirror%/}"; \
      sed -i "s#dl-cdn.alpinelinux.org#${mirror}#g" /etc/apk/repositories; \
    fi \
    && apk add --no-cache \
      bash \
      ca-certificates \
      coreutils \
      curl \
      git \
      ncurses \
      openssh-client \
      procps \
      sudo \
      tmux \
      tzdata \
      vim \
      zoxide \
      zsh \
    && addgroup -g ${USER_GID} ${USERNAME} \
    && adduser -D -u ${USER_UID} -G ${USERNAME} -s /bin/zsh ${USERNAME} \
    && mkdir -p /etc/sudoers.d \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME} \
    && visudo -cf /etc/sudoers.d/${USERNAME} \
    && printf '\nHost *\n  UserKnownHostsFile ~/.cache/ssh_known_hosts ~/.ssh/known_hosts\n' >> /etc/ssh/ssh_config

USER ${USERNAME}
WORKDIR /home/${USERNAME}

# Install plugin managers (antigen, vim-plug, tpm)
RUN git clone --depth=1 https://github.com/zsh-users/antigen.git /home/${USERNAME}/.zsh/antigen \
    && curl -fsSLo /home/${USERNAME}/.vim/autoload/plug.vim --create-dirs https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim \
    && git clone --depth=1 https://github.com/tmux-plugins/tpm.git /home/${USERNAME}/.tmux/plugins/tpm

# Copy dotfiles
COPY --chown=${USERNAME}:${USERNAME} config/antigen-zshrc /home/${USERNAME}/.zshrc
COPY --chown=${USERNAME}:${USERNAME} config/vimrc /home/${USERNAME}/.vimrc
COPY --chown=${USERNAME}:${USERNAME} config/gitconfig /home/${USERNAME}/.gitconfig
COPY --chown=${USERNAME}:${USERNAME} config/gitignore_global /home/${USERNAME}/.gitignore_global
COPY --chown=${USERNAME}:${USERNAME} config/tmux.conf /home/${USERNAME}/.tmux.conf

# Pre-install zsh (antigen), vim (vim-plug), and tmux (tpm) plugins
RUN _ANTIGEN_INTERACTIVE=false zsh -c 'source /home/${USERNAME}/.zshrc' \
    && zasync_commit=$(sed -n 's/.*zasync_commit=\([0-9a-f]*\).*/\1/p' /home/${USERNAME}/.antigen/bundles/marlonrichert/zsh-autocomplete-main/Functions/Init/.autocomplete__async) \
    && if [ -n "$zasync_commit" ]; then \
         mkdir -p /home/${USERNAME}/.cache/zsh/zasync \
         && git init -q /home/${USERNAME}/.cache/zsh/zasync \
         && git -C /home/${USERNAME}/.cache/zsh/zasync fetch -q --depth 1 -- https://github.com/marlonrichert/zasync.git "$zasync_commit" \
         && git -C /home/${USERNAME}/.cache/zsh/zasync checkout -q --detach "$zasync_commit"; \
       fi \
    && vim --not-a-term -u /home/${USERNAME}/.vimrc +'PlugInstall --sync' +qa </dev/null \
    && TMUX_PLUGIN_MANAGER_PATH=/home/${USERNAME}/.tmux/plugins/ /home/${USERNAME}/.tmux/plugins/tpm/bin/install_plugins \
    && mkdir -p /home/${USERNAME}/work /home/${USERNAME}/.cache

WORKDIR /home/${USERNAME}/work

CMD ["zsh"]
