FROM nginx/nginx-unprivileged:1.31.8-alpine-slim

LABEL application="eks-project-nginx"

COPY index.html /usr/share/nginx/html/index.html

USER 101

EXPOSE 8080
