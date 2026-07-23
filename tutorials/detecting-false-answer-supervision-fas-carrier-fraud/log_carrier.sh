#!/bin/bash
# Usage: log_carrier.sh <uniqueid> <carrier>
# Create the table once:
#   CREATE TABLE carrier_route_log (
#     uniqueid VARCHAR(20) PRIMARY KEY, carrier VARCHAR(20), call_date DATETIME,
#     KEY (carrier), KEY (call_date));
mysql -u DBUSER -pDBPASS asterisk -e \
  "INSERT IGNORE INTO carrier_route_log VALUES ('$1','$2',NOW());"
