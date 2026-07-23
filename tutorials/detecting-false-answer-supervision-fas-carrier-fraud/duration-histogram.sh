#!/bin/bash
# ASCII histogram of answered-call durations (1-60s), last 6 hours.
# FAS cutoffs show as isolated spikes at fixed seconds with empty neighbors.
# Know your legitimate peak first: IVR campaigns pile up at audio_length + menu_timeout.
mysql -u DBUSER -pDBPASS asterisk -BN -e "
SELECT length_in_sec, COUNT(*)
FROM vicidial_log
WHERE call_date >= NOW() - INTERVAL 6 HOUR
  AND status NOT IN ('NA','AB','ADC','DC')
  AND length_in_sec BETWEEN 1 AND 60
GROUP BY length_in_sec;" | \
awk '{a[$1]=$2; if($2>m)m=$2} END{for(s=1;s<=60;s++){n=a[s]+0;
  printf "%2ds %5d ",s,n; for(i=0;i<40*n/(m+1);i++)printf "#"; print ""}}'
