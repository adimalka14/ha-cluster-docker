# 🔗 Webz Home Task — HA Cluster with Docker

[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](https://www.docker.com/)
[![Pacemaker](https://img.shields.io/badge/Pacemaker-%2B-orange)](https://clusterlabs.org/pacemaker/)
[![Jenkins](https://img.shields.io/badge/Jenkins-CI-D24939?logo=jenkins&logoColor=white)](https://www.jenkins.io/)

A self-contained **High Availability cluster** running entirely inside Docker containers — three Apache nodes managed by Pacemaker + Corosync behind a Floating IP, with Jenkins continuously monitoring failover.

---

## 📑 Table of Contents

- [Overview](#-overview)
- [Architecture](#-architecture)
- [Project Structure](#-project-structure)
- [Prerequisites](#-prerequisites)
- [How to Run](#-how-to-run)
- [How It Works](#-how-it-works)
- [Testing Failover](#-testing-failover)
- [Failover — Automatic or Manual?](#-failover--automatic-or-manual)
- [Suggestions for Improvement](#-suggestions-for-improvement)

---

## 📖 Overview

| | |
|---|---|
| **Nodes** | `webz-001`, `webz-002`, `webz-003` — Pacemaker + Corosync cluster |
| **Monitor** | `webz-004` — Jenkins |
| **Resource** | A Floating IP, held by exactly one active node at a time |
| **Service** | Apache on each node serves the Floating IP |
| **Monitoring** | Jenkins curls the Floating IP every 5 minutes and logs which node responded |

---

## 🏗 Architecture

![Architecture Diagram](./docs/architecture.png)

---

## 📁 Project Structure

| File / Folder | Description |
|---|---|
| `.env.example` | Template for environment variables — copy to `.env` before running |
| `docker-compose.yml` | Defines all 4 containers and the network |
| `Dockerfile.apache` | Apache + Pacemaker + Corosync image |
| `Dockerfile.jenkins` | Jenkins image with pre-installed plugins |
| `apache-vhost.conf` | Apache Virtual Host configuration |
| `corosync.conf.template` | Corosync cluster communication config |
| `start.sh` | Container startup script |
| `Jenkinsfile` | Jenkins pipeline definition |
| `jenkins-casc.yaml` | Jenkins Configuration as Code |
| `jenkins-logs/` | Log files accessible from the host |

---

## ✅ Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [Docker Compose](https://docs.docker.com/compose/install/)

---

## 🚀 How to Run

> ⚠️ **Push to GitHub first.** The Jenkins job pulls `Jenkinsfile` via SCM from the repo URL configured in [`.env`](.env) (`GITHUB_REPO_URL`) — if that branch isn't pushed yet, the pipeline job will fail to check it out.

```bash
# Clone the repository
git clone https://github.com/adimalka14/ha-cluster-docker
cd ha-cluster-docker

# Create your .env from the template
cp .env.example .env

# Review/edit .env if needed (network subnet, GitHub repo, etc.)
# If "docker-compose up" errors with a subnet pool overlap, change
# SUBNET and the WEBZ_00X_IP / FLOATING_IP values in .env.

# Build and start all containers
docker-compose up -d

# Verify all containers are running
docker ps
```

All cluster/network/repo configuration lives in a single `.env` file (created from [`.env.example`](.env.example)), consumed by `docker-compose.yml` and passed through to the containers — nothing else needs editing.

---

## ⚙️ How It Works

### Cluster Formation

1. All three nodes start Corosync — establishes communication between nodes
2. Pacemaker starts on each node — listens to Corosync for node status
3. `webz-001` (first node) configures cluster resources:
   - Defines the Floating IP (`FLOATING_IP` in [`.env`](.env), default `172.30.0.100`) as a managed resource
   - Sets node priority: `webz-001` (300) → `webz-002` (200) → `webz-003` (100)

### Floating IP Failover

```
Normal state:    webz-001 holds the Floating IP
webz-001 fails:  Corosync detects node is down → Pacemaker moves IP to webz-002
webz-002 fails:  Corosync detects node is down → Pacemaker moves IP to webz-003
```

### Jenkins Monitoring

Jenkins runs a pipeline every 5 minutes:

1. Sends `curl` to the Floating IP
2. Extracts the server name from the HTML response
3. Appends the result to a log file with a timestamp

**Log format:**

```
2026-06-29 10:00:00 | webz-001 | <h1>Junior DevOps Engineer - Home Task</h1>...
2026-06-29 10:05:00 | webz-002 | <h1>Junior DevOps Engineer - Home Task</h1>...
```

---

## 🧪 Testing Failover

| Step | Command | Expected Result |
|---|---|---|
| 1. Check the active node | `docker exec webz-001 crm status` | Shows current Floating IP owner |
| 2. Simulate a node failure | `docker stop webz-001` | Node goes offline |
| 3. Verify the Floating IP moved | `docker exec webz-002 ip addr show` | `webz-002` now holds the Floating IP |
| 4. Check the Jenkins log | `cat jenkins-logs/cluster.log` | New entries show `webz-002` as the responding node |
| 5. Restore the node | `docker start webz-001` | `webz-001` rejoins the cluster and **automatically reclaims** the Floating IP (highest priority score 300) |

---

## 🔄 Failover — Automatic or Manual?

**Automatic** — Pacemaker moves the Floating IP automatically when a node fails.
Configured via `location` constraints in `start.sh`:

```bash
location ip-prefer-001 floating-ip 300: webz-001
location ip-prefer-002 floating-ip 200: webz-002
location ip-prefer-003 floating-ip 100: webz-003
```

**Automatic failback** — when a failed node recovers, Pacemaker automatically moves the IP back to the highest-priority available node based on the `location` scores above.

---

## 💡 Suggestions for Improvement

- **Replace Pacemaker/Corosync with Kubernetes** — K8s handles HA, failover, and service discovery natively without manual cluster configuration
- **Use Nginx instead of Apache** — lighter, easier to configure, better performance for simple static serving
- **Replace Jenkins freestyle with GitHub Actions** — removes the need for a dedicated Jenkins container
- **Add Prometheus + Grafana** — for real-time cluster monitoring instead of log files
