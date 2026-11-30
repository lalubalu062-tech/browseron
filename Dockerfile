FROM lscr.io/linuxserver/chromium:latest

# Nginx install karein (single port routing ke liye)
RUN apt-get update && apt-get install -y nginx && rm -rf /var/lib/apt/lists/*

# Chromium ko public CDP + crash-free RAM settings ke sath configure karein
ENV TZ=Asia/Kolkata
ENV CHROME_CLI="--remote-debugging-port=9222 --remote-allow-origins=* --no-first-run --disable-dev-shm-usage --start-maximized"

# Default Nginx site hata kar apna reverse proxy config dalein
RUN rm -f /etc/nginx/sites-enabled/default && cat <<'EOF' > /etc/nginx/conf.d/proxy.conf
server {
    listen 8080;
    server_name _;

    # 1. Termux Playwright CDP JSON endpoint
    location /json {
        proxy_pass http://127.0.0.1:9222;
        proxy_set_header Host 127.0.0.1:9222;
        proxy_set_header Accept-Encoding "";
        sub_filter_types application/json;
        sub_filter 'ws://127.0.0.1:9222' 'wss://$http_host';
        sub_filter_once off;
    }

    # 2. Termux Playwright CDP WebSocket endpoint
    location /devtools/ {
        proxy_pass http://127.0.0.1:9222;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host 127.0.0.1:9222;
        proxy_buffering off;
        proxy_read_timeout 86400;
    }

    # 3. Public Live Browser UI (Auto-resize + Floating Keyboard bar)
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
EOF

# Container start hote hi Nginx auto-start ho jaye
RUN mkdir -p /custom-cont-init.d && cat <<'EOF' > /custom-cont-init.d/99-start-nginx.sh
#!/bin/bash
nginx
EOF
RUN chmod +x /custom-cont-init.d/99-start-nginx.sh

EXPOSE 8080
