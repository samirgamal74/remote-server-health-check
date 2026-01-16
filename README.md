# Server Health Check Script v1.2

**DevOps Capstone Project** – Monitor multiple remote servers in parallel via SSH with temporary logging.

---

## 📝 Overview

This Bash script allows you to **check the health of multiple remote servers** simultaneously. It performs:

- **System Uptime** – Displays how long the server has been running.
- **Disk Usage** – Monitors the root partition and warns if usage exceeds a defined threshold.
- **Memory Usage** – Checks memory consumption and warns if it exceeds a threshold.
- **SSH Security** – Counts failed SSH login attempts from `/var/log/auth.log`.

The script runs **checks in parallel** with a configurable limit on concurrent jobs. Logs are written to a **temporary file** in `/tmp` and automatically removed after the script finishes.

---

## ⚡ Features

- **Parallel execution** with `MAX_JOBS` limit  
- **Memory and Disk usage warnings**  
- **SSH BatchMode** ensures no password prompts  
- **Temporary log file** automatically cleaned after execution  
- Supports **multiple servers** from a single list file (`servers.txt`)  
- Handles interruptions safely (`CTRL+C`)  

---

## 📋 Requirements

- **Bash 4+**  
- **SSH key-based access** to remote servers (passwordless recommended)  
- `bc` installed for floating point comparisons  

---

## 🛠 Usage

1. Prepare a **server list file**:

```txt
# servers.txt
192.168.1.101
192.168.1.102
192.168.2.201
192.168.2.202
prod-db.example.com
prod-app.example.com
prod-web.example.com
