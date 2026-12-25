#!/bin/bash
# User data for the SG vs NACL lab (Amazon Linux 2023).
# - Installs Apache and serves a simple index page.
# - Runs an egress check every minute: the instance calls an internet
#   endpoint and writes OK or FAIL to /var/www/html/egress.txt.
set -euxo pipefail

dnf install -y httpd
systemctl enable --now httpd

cat > /var/www/html/index.html <<'HTML'
<h1>SG vs NACL lab</h1>
<p>If you can read this, inbound HTTP and its response both passed the SG and the NACL.</p>
HTML

cat > /usr/local/bin/egress-check.sh <<'SCRIPT'
#!/bin/bash
# Outbound HTTPS to the internet. The response comes back to an ephemeral port,
# so a NACL without inbound ephemeral ports makes this check fail.
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
if curl -s -o /dev/null --connect-timeout 5 -m 8 https://checkip.amazonaws.com; then
  RESULT="OK"
else
  RESULT="FAIL"
fi
echo "${TS} ${RESULT}" > /var/www/html/egress.txt
echo "${TS} ${RESULT}" >> /var/www/html/egress-history.txt
tail -n 30 /var/www/html/egress-history.txt > /tmp/egress-history.tmp
mv /tmp/egress-history.tmp /var/www/html/egress-history.txt
chmod 644 /var/www/html/egress.txt /var/www/html/egress-history.txt
SCRIPT
chmod 755 /usr/local/bin/egress-check.sh

cat > /etc/systemd/system/egress-check.service <<'UNIT'
[Unit]
Description=Lab egress check to the internet

[Service]
Type=oneshot
ExecStart=/usr/local/bin/egress-check.sh
UNIT

cat > /etc/systemd/system/egress-check.timer <<'UNIT'
[Unit]
Description=Run the lab egress check every minute

[Timer]
OnBootSec=30s
OnUnitActiveSec=60s
AccuracySec=1s

[Install]
WantedBy=timers.target
UNIT

systemctl daemon-reload
systemctl enable --now egress-check.timer
/usr/local/bin/egress-check.sh
