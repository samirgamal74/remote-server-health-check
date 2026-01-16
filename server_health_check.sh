#!/usr/bin/env bash
#
# server_health_check.sh v1.2
#
# DevOps Capstone: Health check multiple remote servers in parallel
# Logs to a temporary file and cleans it up automatically
#
# Usage: ./server_health_check.sh -f <server_list_file> -u <remote_user>
#

set -euo pipefail

# ---------------- Global Constants ----------------
LOG_FILE=$(mktemp /tmp/server_health.XXXXXX)
readonly LOG_FILE
MAX_JOBS=5                        # Max concurrent servers
active_jobs=0                     # Counter for active background jobs
MAX_MEM_USAGE=85                  # Max memory usage % for warning
MAX_DISK_USAGE=90                 # Max disk usage % for warning

# ---------------- Functions ----------------
log_info() {
  echo "[INFO] $1" | tee -a "$LOG_FILE"
}

log_warning() {
  echo "[WARNING] $1" | tee -a "$LOG_FILE"
}

log_error() {
  echo "[ERROR] $1" | tee -a "$LOG_FILE" >&2
}

print_usage() {
  echo "Usage: $0 -f <server_list_file> -u <remote_user>"
  echo "  -f: File with server list (one per line)"
  echo "  -u: Remote SSH user"
  echo "  -h: Help"
}

# Cleanup function removes the temporary log file
cleanup() {
  echo "Cleaning up temporary log file: $LOG_FILE"
  rm -f "$LOG_FILE"
}
trap cleanup EXIT INT TERM

# ---------------- Health Check ----------------
check_server() {
  local server="$1"
  local user="$2"
  log_info "--- Checking Server: $server ---"

  ssh -n \
    -o ConnectTimeout=5 \
    -o ServerAliveInterval=5 \
    -o ServerAliveCountMax=1 \
    -o BatchMode=yes \
    "${user}@${server}" << 'EOF'

echo "--- System Uptime ---"
uptime

echo "--- Disk Usage (Root /) ---"
DISK_PERCENT=$(df / | awk 'NR==2 {gsub("%","",$5); print $5}')
df -h / | awk 'NR==2 {print "Used: "$5" ("$3"/"$2")"}'
if (( DISK_PERCENT > MAX_DISK_USAGE )); then
    echo "[WARNING] Disk usage above MAX_DISK_USAGE%"
fi

echo "--- Memory Usage ---"
MEM_USED=$(free -m | awk 'NR==2 {print $3}')
MEM_TOTAL=$(free -m | awk 'NR==2 {print $2}')
MEM_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($MEM_USED/$MEM_TOTAL)*100}")
printf "Used: %sMB / Total: %sMB (%.2f%%)\n" "$MEM_USED" "$MEM_TOTAL" "$MEM_PERCENT"
if (( $(echo "$MEM_PERCENT > MAX_MEM_USAGE" | bc -l) )); then
    echo "[WARNING] Memory usage above MAX_MEM_USAGE%!"
fi

echo "--- Security (SSH) ---"
AUTH_LOG="/var/log/auth.log"
if [[ -f "$AUTH_LOG" ]]; then
  count=$(grep -c "Failed password" "$AUTH_LOG")
  echo "Failed SSH Attempts: $count"
else
  echo "Failed SSH Attempts: auth log not found."
fi

EOF

  log_info "--- Finished Check: $server ---"
}

# ---------------- Main ----------------
main() {
  local server_file=""
  local remote_user=""

  while getopts ":f:u:h" opt; do
    case "$opt" in
      f) server_file="$OPTARG" ;;
      u) remote_user="$OPTARG" ;;
      h) print_usage; exit 0 ;;
      \?) log_error "Invalid option: -$OPTARG"; print_usage; exit 1 ;;
      :) log_error "Option -$OPTARG requires an argument."; print_usage; exit 1 ;;
    esac
  done

  if [[ -z "$server_file" || -z "$remote_user" ]]; then
    log_error "Missing required arguments."
    print_usage
    exit 1
  fi

  if [[ ! -f "$server_file" ]]; then
    log_error "Server file not found: $server_file"
    exit 1
  fi

  # Read servers into array
  declare -a servers=()
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    servers+=("$line")
  done < "$server_file"

  if [[ ${#servers[@]} -eq 0 ]]; then
    log_error "No servers found in $server_file. Exiting."
    exit 1
  fi

  log_info "Configuration valid. Found ${#servers[@]} servers."

  # Loop through servers with parallel execution
  for server_host in "${servers[@]}"; do
    check_server "$server_host" "$remote_user" &
    ((active_jobs++))

    if (( active_jobs >= MAX_JOBS )); then
      wait -n
      ((active_jobs--))
    fi
  done

  # Wait for all remaining jobs
  wait
  log_info "All checks completed."
}

# ---------------- Execute ----------------
main "$@"
