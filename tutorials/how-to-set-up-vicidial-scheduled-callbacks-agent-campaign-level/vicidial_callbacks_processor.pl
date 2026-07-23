#!/usr/bin/perl
# ViciDial Scheduled Callbacks Processor
# Runs every 60 seconds via cron:
#   * * * * * /usr/share/astguiclient/vicidial_callbacks_processor.pl >> /var/log/asterisk/vicidial_callbacks.log 2>&1
# Usage: /usr/share/astguiclient/vicidial_callbacks_processor.pl

use strict;
use warnings;
use DBI;
use DateTime;
use DateTime::Format::MySQL;

my $DB_host = 'localhost';
my $DB_user = 'vicidial';
my $DB_pass = 'VICIDIAL_DB_PASSWORD'; # Change this
my $DB_name = 'asterisk';

my $dbh = DBI->connect("DBI:mysql:$DB_name:$DB_host", $DB_user, $DB_pass)
    or die "Cannot connect to database: $DBI::errstr";

# Rate limiting: respect concurrent call limits
my $max_concurrent_callbacks = 10;
my $concurrent_query = "SELECT COUNT(*) as active_callbacks
                       FROM asterisk.vicidial_callbacks
                       WHERE status = 'PROCESSING'";
my $concurrent_sth = $dbh->prepare($concurrent_query);
$concurrent_sth->execute();
my $concurrent = $concurrent_sth->fetchrow_hashref()->{active_callbacks};

if ($concurrent >= $max_concurrent_callbacks) {
    exit(0); # Skip this run if limit reached
}

my $now = DateTime->now();
my $now_mysql = DateTime::Format::MySQL->format_datetime($now);

# Query pending callbacks due within the next 60 seconds
my $query = "SELECT cb.callback_id, cb.lead_id, cb.campaign_id, cb.phone_number,
                    cb.callback_time, cb.attempt_count, cb.max_attempts, vl.phone_number as lead_phone
             FROM vicidial_callbacks cb
             JOIN vicidial_list vl ON cb.lead_id = vl.lead_id
             WHERE cb.status = 'PENDING'
             AND cb.callback_time <= DATE_ADD(NOW(), INTERVAL 60 SECOND)
             AND cb.callback_time > NOW()
             AND cb.attempt_count < cb.max_attempts
             ORDER BY cb.callback_time ASC
             LIMIT 50";

my $sth = $dbh->prepare($query);
$sth->execute() or die "Query failed: $DBI::errstr";

my $callback_count = 0;

while (my $row = $sth->fetchrow_hashref()) {
    my $callback_id = $row->{callback_id};
    my $lead_id = $row->{lead_id};
    my $campaign_id = $row->{campaign_id};
    my $phone_number = $row->{phone_number};
    my $attempt_count = $row->{attempt_count};
    my $max_attempts = $row->{max_attempts};

    # Execute Asterisk originate command
    my $asterisk_cmd = qq{
        Originate(SIP/$phone_number\@callback-carrier,exten,callback-outbound,$phone_number,1,,)
    };

    system("/usr/sbin/asterisk -rx \"$asterisk_cmd\"");

    # Update attempt count
    my $update_query = "UPDATE vicidial_callbacks
                       SET attempt_count = attempt_count + 1,
                           processed_date = NOW()
                       WHERE callback_id = $callback_id";

    $dbh->do($update_query) or warn "Failed to update callback: $DBI::errstr";

    # Log the callback attempt
    system("logger -t vicidial_callbacks 'Callback initiated: lead_id=$lead_id, phone=$phone_number, attempt=" . ($attempt_count + 1) . "/$max_attempts'");

    $callback_count++;
}

# Mark expired callbacks as EXPIRED
my $expire_query = "UPDATE vicidial_callbacks
                   SET status = 'EXPIRED'
                   WHERE status = 'PENDING'
                   AND callback_time < DATE_SUB(NOW(), INTERVAL 24 HOUR)";

$dbh->do($expire_query);

# Mark max-attempt callbacks as FAILED
my $fail_query = "UPDATE vicidial_callbacks
                 SET status = 'FAILED'
                 WHERE status = 'PENDING'
                 AND attempt_count >= max_attempts";

$dbh->do($fail_query);

$dbh->disconnect();

exit(0);
