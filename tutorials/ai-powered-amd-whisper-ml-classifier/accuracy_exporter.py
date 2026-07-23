# /opt/amd-service/accuracy_exporter.py
"""
Prometheus exporter that queries the ai_amd_log table and publishes
accuracy metrics. Run as a cron job every 5 minutes.
"""

import mysql.connector
from prometheus_client import CollectorRegistry, Gauge, push_to_gateway

registry = CollectorRegistry()
accuracy = Gauge('amd_accuracy_rate', 'AMD accuracy over last 24h', registry=registry)
false_pos = Gauge('amd_false_positive_rate', 'False positive rate over last 24h', registry=registry)
total = Gauge('amd_decisions_total_24h', 'Total AMD decisions in last 24h', registry=registry)

conn = mysql.connector.connect(
    host="YOUR_SERVER_IP",
    user="grafana_ro",
    password="YOUR_DB_PASSWORD",
    database="asterisk",
)
cursor = conn.cursor(dictionary=True)

cursor.execute("""
    SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN
            (amd_result='HUMAN' AND agent_disposition IN ('A','SALE','CALLBK','NI','NP','DEC'))
            OR (amd_result='MACHINE' AND agent_disposition IN ('AA','AM','AL','ADC','AFAX'))
            THEN 1 ELSE 0 END) AS correct,
        SUM(CASE WHEN amd_result='MACHINE'
            AND agent_disposition IN ('A','SALE','CALLBK','NI','NP','DEC')
            THEN 1 ELSE 0 END) AS false_pos
    FROM ai_amd_log
    WHERE call_date >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
    AND agent_disposition IS NOT NULL
""")

row = cursor.fetchone()
if row and row['total'] > 0:
    accuracy.set(row['correct'] / row['total'])
    if row['correct'] > 0:
        false_pos.set(row['false_pos'] / row['total'])
    total.set(row['total'])

push_to_gateway('localhost:9091', job='amd_accuracy', registry=registry)
conn.close()
