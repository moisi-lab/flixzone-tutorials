// Callback button handler for the agent screen (/var/www/html/agc/vicidial.php)
function schedule_callback_form() {
  var callback_time = prompt("Enter callback time (YYYY-MM-DD HH:MM:SS):", new Date().toISOString().slice(0, 19));

  if (callback_time) {
    var callback_phone = prompt("Callback phone number:", document.getElementById('phone_number').value);
    var callback_notes = prompt("Callback notes:", "");

    var xhr = new XMLHttpRequest();
    xhr.open("POST", "/agc/schedule_callback.php", true);
    xhr.setRequestHeader("Content-Type", "application/x-www-form-urlencoded");
    xhr.onload = function() {
      if (xhr.status === 200) {
        alert("Callback scheduled successfully!");
        log_callback_in_notes(callback_time, callback_notes);
      }
    };
    xhr.send("lead_id=" + encodeURIComponent(lead_id) +
             "&callback_time=" + encodeURIComponent(callback_time) +
             "&callback_phone=" + encodeURIComponent(callback_phone) +
             "&callback_notes=" + encodeURIComponent(callback_notes) +
             "&campaign_id=" + encodeURIComponent(campaign_id) +
             "&user_id=" + encodeURIComponent(user_id));
  }
}
