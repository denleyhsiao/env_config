FROM alpine:3.22

RUN apk add --update curl zsh git vim tmux
RUN sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

RUN addgroup dev_env && adduser -S -G dev_env denley
USER denley
WORKDIR /home/denley
