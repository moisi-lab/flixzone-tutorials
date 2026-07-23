#!/bin/bash
# /usr/local/bin/convert-recordings.sh
# Convert WAV recordings to MP3 and archive

RECORDINGS_DIR="/var/lib/freeswitch/recordings"
ARCHIVE_DIR="/var/lib/freeswitch/recordings-mp3"
LOG="/var/log/recording-convert.log"

# Install lame if not present
which lame > /dev/null 2>&1 || apt-get install -y lame

# Process WAV files older than 5 minutes (avoid in-progress recordings)
find "${RECORDINGS_DIR}" -name "*.wav" -type f -mmin +5 | while read WAV_FILE; do
  # Build MP3 path (mirror directory structure)
  REL_PATH="${WAV_FILE#${RECORDINGS_DIR}/}"
  MP3_FILE="${ARCHIVE_DIR}/${REL_PATH%.wav}.mp3"
  MP3_DIR=$(dirname "${MP3_FILE}")

  # Create directory
  mkdir -p "${MP3_DIR}"

  # Convert
  if lame --quiet -V2 "${WAV_FILE}" "${MP3_FILE}" 2>/dev/null; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') Converted: ${REL_PATH}" >> "${LOG}"
    # Delete original WAV after successful conversion
    rm -f "${WAV_FILE}"
  else
    echo "$(date '+%Y-%m-%d %H:%M:%S') FAILED: ${REL_PATH}" >> "${LOG}"
  fi
done

# Clean up empty directories
find "${RECORDINGS_DIR}" -type d -empty -delete 2>/dev/null
