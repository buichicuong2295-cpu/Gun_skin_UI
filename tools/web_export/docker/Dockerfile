# Static site of a web export: tools/web_export/deploy.ps1 stages site/ next to this file and deploys the folder with
# `zdeploy app deploy --local --build-type dockerfile`. site/ already holds the .gz siblings (gzip_static).
# Stable nginx, pinned; apk upgrade picks up the OS fixes released after the tag (the portal's Trivy scan counts them).
# Before bumping the tag: bash ~/.claude/skills/trivy-prescan/scripts/prescan.sh tools/web_export/docker
FROM nginx:1.30.6-alpine
RUN apk upgrade --no-cache
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site/ /usr/share/nginx/html/
EXPOSE 80
