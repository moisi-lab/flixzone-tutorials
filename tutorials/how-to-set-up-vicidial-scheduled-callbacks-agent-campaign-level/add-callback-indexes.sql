-- Strategic indexes to improve callback query performance
CREATE INDEX idx_callbacks_status_time ON vicidial_callbacks(status, callback_time);
CREATE INDEX idx_callbacks_campaign_time ON vicidial_callbacks(campaign_id, callback_time);
CREATE INDEX idx_callbacks_lead ON vicidial_callbacks(lead_id);
CREATE INDEX idx_list_callback ON vicidial_list(callback_date, callback_type);
