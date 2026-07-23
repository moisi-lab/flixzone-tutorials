#!/bin/bash
# Store per-campaign CID mappings in AstDB (Asterisk internal database)
sudo asterisk -rx "database put CAMPAIGN_CID campaign_1 15551234567"
sudo asterisk -rx "database put CAMPAIGN_CID campaign_2 16175550123"
sudo asterisk -rx "database put CAMPAIGN_CID campaign_3 12125559999"

# Verify storage
sudo asterisk -rx "database show CAMPAIGN_CID"

# Reload dialplan after adding the AstDB lookup context
sudo asterisk -rx "dialplan reload"
