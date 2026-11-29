FROM nginx:1.27-alpine

LABEL maintainer="Rubesh"
LABEL application="eks-project-nginx"

COPY index.html /usr/share/nginx/html/index.html

EXPOSE 80
