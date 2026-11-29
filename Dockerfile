FROM nginxinc/nginx-unprivileged:1.27-alpine

LABEL application="eks-project-nginx"

COPY index.html /usr/share/nginx/html/index.html

USER 101

EXPOSE 8080
