FROM lscr.io/linuxserver/chromium:latest

RUN apt-get update && apt-get install -y nginx && rm -rf /var/lib/apt/lists/* \
    && cp /usr/sbin/nginx /usr/local/bin/cdp-proxy

ENV TZ=Asia/Kolkata
ENV CHROME_CLI="--remote-debugging-port=9222 --remote-allow-origins=* --no-first-run --disable-dev-shm-usage --start-maximized"

RUN cat <<'EOF' > /etc/nginx/custom8080.conf
user root;
daemon off;
pid /tmp/cdp-proxy.pid;
error_log /dev/stderr info;

events {
    worker_connections 1024;
}

http {
    access_log /dev/stdout;
    client_body_temp_path /tmp/cdp_body;
    proxy_temp_path /tmp/cdp_proxy;
    fastcgi_temp_path /tmp/cdp_fastcgi;
    uwsgi_temp_path /tmp/cdp_uwsgi;
    scgi_temp_path /tmp/cdp_scgi;

    server {
        listen 0.0.0.0:8080;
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

RUN mkdir -p /custom-services.d && cat <<'EOF' > /custom-services.d/cdp-proxy
#!/usr/bin/with-contenv bash
exec /usr/local/bin/cdp-proxy -c /etc/nginx/custom8080.conf
EOF
RUN chmod +x /custom-services.d/cdp-proxy

EXPOSE 8080
