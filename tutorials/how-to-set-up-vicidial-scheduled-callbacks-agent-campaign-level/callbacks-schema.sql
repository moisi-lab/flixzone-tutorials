-- Create the vicidial_callbacks table (if it doesn't exist)
CREATE TABLE `vicidial_callbacks` (
  `callback_id` int(11) NOT NULL AUTO_INCREMENT,
  `lead_id` int(11) NOT NULL,
  `campaign_id` varchar(8) NOT NULL,
  `callback_time` datetime NOT NULL,
  `callback_type` varchar(10) DEFAULT 'AGENT',
  `user_id` varchar(20) DEFAULT NULL,
  `phone_number` varchar(20) NOT NULL,
  `notes` text,
  `status` varchar(20) DEFAULT 'PENDING',
  `created_date` datetime DEFAULT CURRENT_TIMESTAMP,
  `processed_date` datetime DEFAULT NULL,
  `attempt_count` int(11) DEFAULT 0,
  `max_attempts` int(11) DEFAULT 3,
  PRIMARY KEY (`callback_id`),
  KEY `idx_campaign_time` (`campaign_id`, `callback_time`),
  KEY `idx_lead_campaign` (`lead_id`, `campaign_id`),
  KEY `idx_status` (`status`),
  KEY `idx_callback_time` (`callback_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

-- Add callback fields to vicidial_list
ALTER TABLE `vicidial_list` ADD COLUMN IF NOT EXISTS `callback_date` datetime DEFAULT NULL;
ALTER TABLE `vicidial_list` ADD COLUMN IF NOT EXISTS `callback_type` varchar(10) DEFAULT 'AGENT';
ALTER TABLE `vicidial_list` ADD COLUMN IF NOT EXISTS `last_callback_attempt` datetime DEFAULT NULL;

CREATE INDEX idx_callback_date ON vicidial_list(callback_date);

-- Extend vicidial_closer_log for callback tracking
ALTER TABLE `vicidial_closer_log` ADD COLUMN IF NOT EXISTS `scheduled_callback` datetime DEFAULT NULL;
ALTER TABLE `vicidial_closer_log` ADD COLUMN IF NOT EXISTS `callback_phone` varchar(20) DEFAULT NULL;
ALTER TABLE `vicidial_closer_log` ADD COLUMN IF NOT EXISTS `callback_notes` text;

CREATE INDEX idx_scheduled_callback ON vicidial_closer_log(scheduled_callback);
