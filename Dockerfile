FROM docker:29-cli AS cli
FROM node:24-bookworm-slim
COPY --from=cli /usr/local/bin/docker /usr/local/bin/docker
ENV FAMILIAR_HOST=0.0.0.0 FAMILIAR_PORT=4317 FAMILIAR_DATA_DIR=/data
RUN mkdir /data && chown node:node /data
WORKDIR /opt/familiar
RUN --mount=type=bind,source=familiar.tgz,target=/tmp/familiar.tgz \
    tar -xzf /tmp/familiar.tgz --strip-components=1 && \
    npm install --omit=dev --ignore-scripts --no-audit --no-fund && \
    npm cache clean --force
COPY LICENSE /usr/share/doc/familiar/LICENSE
LABEL org.opencontainers.image.licenses="MIT"
USER node
EXPOSE 4317
CMD ["node", "familiar.js", "serve"]
