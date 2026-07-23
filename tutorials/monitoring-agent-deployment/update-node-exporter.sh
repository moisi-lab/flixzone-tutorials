#!/bin/bash
# update-node-exporter.sh -- Update node_exporter on all servers
VERSION="1.8.0"
SERVERS=("SERVER_A_IP:9322:alpha" "SERVER_B_IP:9322:bravo" "SERVER_C_IP:9322:charlie")

for entry in "${SERVERS[@]}"; do
    IFS=: read -r ip port label <<< "$entry"
    echo "=== Updating ${label} (${ip}) ==="
    ssh -p ${port} root@${ip} bash << EOF
        systemctl stop node_exporter
        cd /tmp
        curl -sL "https://github.com/prometheus/node_exporter/releases/download/v${VERSION}/node_exporter-${VERSION}.linux-amd64.tar.gz" | tar xz
        cp "node_exporter-${VERSION}.linux-amd64/node_exporter" /usr/local/bin/
        rm -rf "node_exporter-${VERSION}.linux-amd64"*
        systemctl start node_exporter
        echo "  Updated to ${VERSION}"
EOF
done
