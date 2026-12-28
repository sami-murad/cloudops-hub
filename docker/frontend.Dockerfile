# Build from the repository's main folder:
#   docker build -f docker/frontend.Dockerfile -t cloudops-hub-web .

FROM node:24-alpine AS build
WORKDIR /src
COPY frontend/package.json frontend/package-lock.json frontend/.npmrc ./
RUN npm ci --no-audit --no-fund
COPY frontend/ ./
RUN npm run build

# This nginx image runs as a normal user and listens on port 8080.
FROM nginx/nginx-unprivileged:stable-alpine
# Installs security fixes that Alpine released after this base image was built. Named packages
# only, so that nginx itself never changes by accident.
USER root
RUN apk upgrade --no-cache busybox busybox-binsh ssl_client
ENV API_UPSTREAM=http://api:5000 NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1
COPY docker/nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY docker/nginx/security-headers.conf /etc/nginx/security-headers.conf
COPY --from=build /src/dist /usr/share/nginx/html
# Already the default of this image. Written here so that a changed base cannot make it root.
USER 101:101
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/healthz"]
