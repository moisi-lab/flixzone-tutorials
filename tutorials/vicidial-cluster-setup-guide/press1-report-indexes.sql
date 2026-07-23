-- Composite index for the date+campaign filter (most selective)
ALTER TABLE vicidial_outbound_ivr_log
  ADD INDEX idx_eventdate_campaign (event_date, campaign_id);

-- The joins
ALTER TABLE vicidial_outbound_ivr_log ADD INDEX idx_uniqueid (uniqueid);
ALTER TABLE vicidial_outbound_ivr_log ADD INDEX idx_leadid   (lead_id);

-- recording_log join
ALTER TABLE recording_log ADD INDEX idx_vicidialid (vicidial_id);
