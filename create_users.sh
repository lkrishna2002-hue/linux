#!/bin/bash
#
# Script Name: create_users.sh
# Description: Automates user account creation and group management.
# Author: Leela (SysOps Challenge)
# Date: 2025-11-12
#
# Usage:
#   sudo ./create_users.sh employees.txt
#
# Security:
#   - Stores passwords in /var/secure/user_passwords.txt (chmod 600)
#   - Logs actions in /var/log/user_management.log (chmod 600)
#   - Skips existing users gracefully

# ================================
# CONFIGURATION
# ================================
INPUT_FILE="$1"
PASSWORD_FILE="/var/secure/user_passwords.txt"
LOG_FILE="/var/log/user_management.log"

# Ensure root privileges
if [[ $EUID -ne 0 ]]; then
  echo "Please run as root or using sudo."
  exit 1
fi

# Validate input file
if [[ -z "$INPUT_FILE" || ! -f "$INPUT_FILE" ]]; then
  echo "Usage: $0 <input_file>"
  exit 1
fi

# Create secure directories and files
mkdir -p /var/secure
touch "$PASSWORD_FILE" "$LOG_FILE"
chmod 600 "$PASSWORD_FILE" "$LOG_FILE"

# ================================
# MAIN LOGIC
# ================================
while IFS= read -r line; do
  # Skip blank lines or comments
  [[ -z "$line" || "$line" =~ ^# ]] && continue

  # Remove spaces
  clean_line=$(echo "$line" | tr -d '[:space:]')

  # Split username and groups
  username=$(echo "$clean_line" | cut -d';' -f1)
  groups=$(echo "$clean_line" | cut -d';' -f2)

  echo "Processing user: $username" | tee -a "$LOG_FILE"

  # Create groups if needed
  IFS=',' read -ra group_list <<< "$groups"
  for grp in "${group_list[@]}"; do
    if [[ -n "$grp" ]]; then
      if ! getent group "$grp" > /dev/null; then
        groupadd "$grp"
        echo "Created group: $grp" >> "$LOG_FILE"
      fi
    fi
  done

  # Check if user exists
  if id "$username" &>/dev/null; then
    echo "User '$username' already exists. Skipping." | tee -a "$LOG_FILE"
    continue
  fi

  # Create user with home directory and default group
  useradd -m -s /bin/bash -G "$groups" "$username"
  if [[ $? -ne 0 ]]; then
    echo "Failed to create user '$username'." | tee -a "$LOG_FILE"
    continue
  fi

  # Set permissions for home directory
  chown -R "$username":"$username" "/home/$username"
  chmod 700 "/home/$username"

  # Generate a random 12-character password
  password=$(openssl rand -base64 12)

  # Set password for user
  echo "$username:$password" | chpasswd

  # Save to secure file
  echo "$username : $password" >> "$PASSWORD_FILE"

  echo "User '$username' created successfully with groups: $groups" | tee -a "$LOG_FILE"

done < "$INPUT_FILE"

echo "User creation process completed. Logs at $LOG_FILE"
