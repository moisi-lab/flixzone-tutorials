# ViciDial Maintenance Schedule

## Daily (2 AM)
- Archive records older than 180 days
- Delete archived API logs older than 30 days
- Optimize main tables
- Check database integrity

## Weekly (Sunday 3 AM)
- Full database backup
- Verify backup integrity
- Monitor database growth trend

## Monthly (1st of month, 4 AM)
- Archive records older than 90 days  
- Clean orphaned/test records
- Rebuild indexes
- Generate capacity report

## Quarterly
- Review retention policy
- Plan capacity expansion if needed
