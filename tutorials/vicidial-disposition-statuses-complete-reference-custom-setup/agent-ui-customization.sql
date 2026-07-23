-- Agent-facing disposition UI customization

-- Hide a disposition from agents (system-assigned only)
UPDATE vicidial_statuses
SET agent_viewable = 'N'
WHERE status = 'ABANDON';

-- Show a disposition to agents
UPDATE vicidial_statuses
SET agent_viewable = 'Y'
WHERE status = 'WARM';

-- Grouping via status_details (shown as tooltip/hover in some UI versions)
UPDATE vicidial_statuses
SET status_details = 'SALES_GROUP: Prospect converted to customer'
WHERE status = 'SALE';

UPDATE vicidial_statuses
SET status_details = 'SALES_GROUP: Prospect interested but not ready'
WHERE status = 'WARM';

UPDATE vicidial_statuses
SET status_details = 'REJECTION_GROUP: Lead not interested in product'
WHERE status = 'NOTINT';

-- Custom dropdown order via numeric prefixes (ViciDial sorts by status_name)
UPDATE vicidial_statuses
SET status_name = '01 - Sale'
WHERE status = 'SALE';

UPDATE vicidial_statuses
SET status_name = '02 - Callback'
WHERE status = 'CALLB';

UPDATE vicidial_statuses
SET status_name = '99 - Abandoned'
WHERE status = 'ABANDON';
