-- ODBC-based voicemail metadata storage (alternative to astdb)

CREATE TABLE asterisk.voicemail_msgs (
  id INT AUTO_INCREMENT PRIMARY KEY,
  context VARCHAR(50),
  mailbox VARCHAR(50),
  callerid VARCHAR(50),
  duration INT,
  message_date DATETIME,
  is_read ENUM('Y','N') DEFAULT 'N',
  INDEX idx_context_mailbox (context, mailbox),
  INDEX idx_date (message_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;
