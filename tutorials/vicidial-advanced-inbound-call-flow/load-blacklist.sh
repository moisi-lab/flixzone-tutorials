#!/bin/bash
# /usr/local/bin/load-blacklist.sh
# One number per line in blacklist.txt
while IFS= read -r number; do
    number=$(echo "$number" | tr -d '[:space:]')
    [ -z "$number" ] && continue
    asterisk -rx "database put blacklist \"$number\" \"1\""
    echo "Blacklisted: $number"
done < /path/to/blacklist.txt
