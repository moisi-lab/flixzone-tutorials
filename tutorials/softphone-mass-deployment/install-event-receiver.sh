#!/bin/bash
# Install and start the ViciPhone event receiver as a systemd service
# Install and start
sudo mkdir -p /opt/viciphone-events
sudo cp viciphone_events.py /opt/viciphone-events/
sudo pip3 install fastapi uvicorn
sudo systemctl daemon-reload
sudo systemctl enable --now viciphone-events

# Verify
curl http://localhost:8090/status
