# Optional: the chart runs stock nginx with the page from a ConfigMap, so you
# do not need to build this image for the lab. It exists so you can practise
# the "build my own image, push it, point the chart at it" flow later.
FROM nginx:1.27-alpine
COPY index.html /usr/share/nginx/html/index.html
EXPOSE 80
