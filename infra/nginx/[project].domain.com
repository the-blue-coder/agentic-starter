server {
	listen 80;
	server_name [project].domain.com;
	return 301 https://$host$request_uri;
}

server {
	listen 443 ssl;
	server_name [project].domain.com;

	ssl_certificate /etc/letsencrypt/live/[project].domain.com/fullchain.pem;
	ssl_certificate_key /etc/letsencrypt/live/[project].domain.com/privkey.pem;

	# Security headers - declared at server level so they survive certbot's
	# rewrite of the `location /` block on renewal. Raise HSTS to
	# max-age=31536000 once the domain is confirmed HTTPS-only for good;
	# add includeSubDomains only if every subdomain is HTTPS too.
	add_header Strict-Transport-Security "max-age=2592000" always;
	add_header X-Content-Type-Options "nosniff" always;
	add_header Referrer-Policy "strict-origin-when-cross-origin" always;
	add_header X-Frame-Options "SAMEORIGIN" always;
	server_tokens off;

	# Report-only: blocks nothing. Adjust the origins per project and enforce once the
	# browser console is clean (see "Content-Security-Policy" in .context/infra.md).
	add_header Content-Security-Policy-Report-Only "default-src 'self'; script-src 'self' 'unsafe-inline' https://*.googletagmanager.com; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://b.[project].domain.com https://*.google-analytics.com https://*.googletagmanager.com; font-src 'self' data:; connect-src 'self' https://b.[project].domain.com https://mercure.madainsight.com https://*.google-analytics.com https://*.analytics.google.com https://*.googletagmanager.com; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'self'" always;

	location / {
		proxy_pass http://127.0.0.1:[FRONTEND_PORT];
		proxy_http_version 1.1;
		proxy_set_header Upgrade $http_upgrade;
		proxy_set_header Connection 'upgrade';
		proxy_set_header Host $host;
		proxy_set_header X-Real-IP $remote_addr;
		proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
		proxy_set_header X-Forwarded-Proto $scheme;
		proxy_cache_bypass $http_upgrade;
	}
}
