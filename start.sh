#!/bin/bash

# Create HTML page with server name
cat > /var/www/html/index.html << EOF
<h1>Junior DevOps Engineer - Home Task</h1>
<p>Server: ${SERVER_NAME}</p>
EOF

# Render corosync config from template - fills in node IPs from env vars
envsubst < /etc/corosync/corosync.conf.template > /etc/corosync/corosync.conf

# Start corosync first - cluster communication layer
service corosync start

# Wait for corosync to be ready before starting pacemaker
sleep 5

# Start pacemaker - cluster resource manager
service pacemaker start

# Start apache web server
service apache2 start

# Only the first node configures the cluster resources
# This prevents duplicate configuration from multiple nodes
if [ "${SERVER_NAME}" = "webz-001" ]; then

    echo "Waiting for all nodes to join the cluster..."
    sleep 15

    crm configure << EOF

    # Disable STONITH - not needed in Docker environment
    property stonith-enabled=false

    # Ignore quorum policy - allows cluster to function with less than majority of nodes
    property no-quorum-policy=ignore

    # Define Floating IP as a cluster resource
    # ocf:heartbeat:IPaddr2 is the standard resource agent for IP addresses
    primitive floating-ip ocf:heartbeat:IPaddr2 \
        params ip=${FLOATING_IP} cidr_netmask=24 \
        op monitor interval=10s

    # Set node preferences for floating IP
    # Higher score = higher priority to hold the floating IP
    location ip-prefer-001 floating-ip 300: webz-001
    location ip-prefer-002 floating-ip 200: webz-002
    location ip-prefer-003 floating-ip 100: webz-003
EOF

fi

# Keep container running
tail -f /dev/null