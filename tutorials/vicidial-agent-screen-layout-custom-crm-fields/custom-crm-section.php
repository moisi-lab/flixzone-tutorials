<?php
// Example of adding a custom section to the agent screen (vicidial.php)
// Insert after the standard lead fields in the HTML form construction
// (around line 2000-3000 in /usr/src/astguiclient/agc/vicidial.php)
?>
<!-- Custom CRM Section -->
<table class="customcrmtable" width="100%">
<tr>
<td class="label">Customer Tier:</td>
<td><input type="text" name="customer_tier" id="customer_tier" maxlength="50" size="30" /></td>
</tr>
<tr>
<td class="label">Previous Purchase:</td>
<td><input type="text" name="previous_purchase_amount" id="previous_purchase_amount" maxlength="10" size="30" /></td>
</tr>
</table>
