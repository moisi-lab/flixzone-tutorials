# Create directory for voicemail drop recordings
mkdir -p /var/lib/asterisk/sounds/vmdrop

# Record your messages as WAV files, then convert for Asterisk:
# Asterisk prefers: 8kHz, 16-bit, mono, signed linear (SLN) or WAV

# Convert an MP3/WAV recording to Asterisk-compatible format:
sox input_message.mp3 -r 8000 -c 1 -e signed-integer -b 16 \
    /var/lib/asterisk/sounds/vmdrop/default_vmdrop.wav

# Create campaign-specific versions:
sox uk_sales_message.mp3 -r 8000 -c 1 -e signed-integer -b 16 \
    /var/lib/asterisk/sounds/vmdrop/vmdrop_ukcamp.wav

sox italy_message.mp3 -r 8000 -c 1 -e signed-integer -b 16 \
    /var/lib/asterisk/sounds/vmdrop/vmdrop_italy_camp.wav

# Verify the files:
soxi /var/lib/asterisk/sounds/vmdrop/*.wav

# Set permissions
chown -R asterisk:asterisk /var/lib/asterisk/sounds/vmdrop/
