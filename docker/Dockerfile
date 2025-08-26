FROM alpine:3.22

RUN apk add --update git vim tmux

RUN addgroup dev_env && adduser -S -G dev_env denley
USER denley
WORKDIR /home/denley
