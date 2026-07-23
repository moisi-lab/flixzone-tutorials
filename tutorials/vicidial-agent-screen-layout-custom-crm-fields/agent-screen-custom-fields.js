// Custom field JavaScript for the ViciDial agent screen
// Add these functions to the vicidial.php JavaScript section

// Populate custom fields from the database when a lead is loaded
function populate_custom_fields(lead_id) {
    $.ajax({
        type: "POST",
        url: "/agc/ajax_load_custom_fields.php",
        data: {
            lead_id: lead_id,
            action: "get_custom_fields"
        },
        success: function(response) {
            var fields = JSON.parse(response);

            if (fields.customer_tier) {
                document.getElementById('customer_tier').value = fields.customer_tier;
            }
            if (fields.previous_purchase_amount) {
                document.getElementById('previous_purchase_amount').value = fields.previous_purchase_amount;
            }
            if (fields.last_contact_date) {
                document.getElementById('last_contact_date').value = fields.last_contact_date;
            }
        }
    });
}

// Dynamic field dependencies — show/hide VIP fields based on tier
document.getElementById('customer_tier').addEventListener('change', function() {
    var tier = this.value;

    if (tier === 'Platinum') {
        // Show VIP fields
        document.getElementById('previous_purchase_amount').parentElement.parentElement.style.display = 'table-row';
        document.getElementById('vip_notes').parentElement.parentElement.style.display = 'table-row';
    } else {
        // Hide VIP fields
        document.getElementById('previous_purchase_amount').parentElement.parentElement.style.display = 'none';
        document.getElementById('vip_notes').parentElement.parentElement.style.display = 'none';
    }
});

// Client-side validation before saving a custom field
function validate_field_before_save(field_name, field_value, field_type) {
    switch(field_type) {
        case 'NUMERIC':
            if (isNaN(field_value)) {
                alert('Please enter a valid number');
                return false;
            }
            break;
        case 'EMAIL':
            var email_pattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
            if (!email_pattern.test(field_value)) {
                alert('Please enter a valid email address');
                return false;
            }
            break;
        case 'PHONE':
            var phone_clean = field_value.replace(/[^0-9]/g, '');
            if (phone_clean.length < 10) {
                alert('Phone number must be at least 10 digits');
                return false;
            }
            break;
    }
    return true;
}
