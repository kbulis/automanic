FROM node:24-alpine

# Installs serve, the static file server, for every user.
RUN npm install --global --no-audit --no-fund serve@14.2.8

# Runs as service, uid and gid 1000, in place of the image's own node user,
# which holds that uid.
RUN deluser --remove-home node \
 && addgroup -g 1000 service \
 && adduser -D -u 1000 -G service service

WORKDIR /service
COPY src ./src

USER service
EXPOSE 8000
CMD [ "serve", "--no-clipboard", "--no-port-switching", "--listen", "tcp://0.0.0.0:8000", "src" ]
