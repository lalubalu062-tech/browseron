FROM lscr.io/linuxserver/chromium:latest

RUN apt-get update && apt-get install -y nginx && rm -rf /var/lib/apt/lists/*

ENV TZ=Asia/Kolkata
ENV CHROME_CLI="--remote-debugging-port=9222 --remote-allow-origins=* --no-first-run --disable-dev-shm-usage --start-maximized"

# Alag isolated Nginx config (port 8080 ke liye)
RUN cat <<'EOF' > /etc/nginx/custom8080.conf
pid /tmp/nginx8080.pid;
error_log /tmp/nginx8080_error.log;
events {
    worker_connections 1024;
}
http {
    access_log /tmp/nginx8080_access.log;
    server {
        listen 8080;
        server_name _;

        # 1. Termux Playwright CDP JSON
        location /json {
            proxy_pass http://127.0.0.1:9222;
            proxy_set_header Host 127.0.0.1:9222;
            proxy_set_header Accept-Encoding "";
            sub_filter_types application/json;
            sub_filter 'ws://127.0.0.1:9222' 'wss://$http_host';
            sub_filter_once off;
        }

        # 2. Termux Playwright CDP WebSocket
        location /devtools/ {
            proxy_pass http://127.0.0.1:9222;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_set_header Host 127.0.0.1:9222;
            proxy_buffering off;
            proxy_read_timeout 86400;
        }

        # 3. Public Live Browser UI
        location / {
            proxy_pass http://127.0.0.1:3000;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_set_header Host $http_host;
            proxy_buffering off;
            proxy_read_timeout 86400;
        }
    }
}
EOF

# Container start hote hi hamara 8080 proxy start ho jaye
RUN mkdir -p /custom-cont-init.d && cat <<'EOF' > /custom-cont-init.d/99-proxy8080.sh
#!/bin/bash
nginx -c /etc/nginx/custom8080.conf
EOF
RUN chmod +x /custom-cont-init.d/99-proxy8080.sh

EXPOSE 8080
