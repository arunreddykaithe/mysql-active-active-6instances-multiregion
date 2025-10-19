#!/bin/bash
set -e

# Logging
exec > >(tee /var/log/proxysql-setup.log)
exec 2>&1

echo "========================================="
echo "ProxySQL Installation and Configuration"
echo "========================================="

# Update system
echo "Updating system packages..."
dnf update -y

# Install MySQL client
echo "Installing MySQL client..."
dnf install -y mariadb105


# Install ProxySQL
echo "Installing ProxySQL..."
cat > /etc/yum.repos.d/proxysql.repo << 'EOF'
[proxysql]
name=ProxySQL Repository
baseurl=https://repo.proxysql.com/ProxySQL/proxysql-2.5.x/centos/8
gpgcheck=1
gpgkey=https://repo.proxysql.com/ProxySQL/proxysql-2.5.x/repo_pub_key
EOF

dnf install -y proxysql

# Configure ProxySQL
echo "Configuring ProxySQL..."
cat > /etc/proxysql.cnf << 'EOF'
datadir="/var/lib/proxysql"

admin_variables=
{
    admin_credentials="${admin_user}:${admin_password}"
    mysql_ifaces="0.0.0.0:6032"
}

mysql_variables=
{
    threads=4
    max_connections=2048
    default_query_delay=0
    default_query_timeout=36000000
    have_compress=true
    poll_timeout=2000
    interfaces="0.0.0.0:3306"
    default_schema="information_schema"
    stacksize=1048576
    server_version="8.0.39"
    connect_timeout_server=3000
    monitor_username="${monitor_user}"
    monitor_password="${monitor_password}"
    monitor_history=600000
    monitor_connect_interval=60000
    monitor_ping_interval=10000
    monitor_read_only_interval=1500
    monitor_read_only_timeout=500
    ping_interval_server_msec=120000
    ping_timeout_server=500
    commands_stats=true
    sessions_sort=true
    connect_retries_on_failure=10
}

mysql_servers=
(
%{ for server in mysql_servers ~}
    {
        address="${split(":", server)[0]}"
        port=${split(":", server)[1]}
        hostgroup=0
        max_connections=200
        comment="${server}"
    },
%{ endfor ~}
)

mysql_users=
(
    {
        username = "${mysql_user}"
        password = "${mysql_password}"
        default_hostgroup = 0
        active = 1
    }
)

mysql_query_rules=
(
    {
        rule_id=1
        active=1
        match_pattern="^SELECT .* FOR UPDATE$"
        destination_hostgroup=0
        apply=1
    },
    {
        rule_id=2
        active=1
        match_pattern="^SELECT"
        destination_hostgroup=0
        apply=1
    }
)
EOF

# Start ProxySQL
echo "Starting ProxySQL..."
systemctl enable proxysql
systemctl start proxysql

# Wait for ProxySQL to be ready
sleep 10

# Create monitor user on MySQL servers
echo "Creating monitor user on MySQL servers..."
%{ for server in mysql_servers ~}
mysql -h ${split(":", server)[0]} -P ${split(":", server)[1]} -u ${mysql_user} -p'${mysql_password}' << MYSQL_EOF || true
CREATE USER IF NOT EXISTS '${monitor_user}'@'%' IDENTIFIED BY '${monitor_password}';
GRANT REPLICATION CLIENT, SUPER ON *.* TO '${monitor_user}'@'%';
FLUSH PRIVILEGES;
MYSQL_EOF
%{ endfor ~}

# Configure Group Replication monitoring
echo "Configuring Group Replication monitoring..."
mysql -h 127.0.0.1 -P 6032 -u${admin_user} -p'${admin_password}' << 'PROXY_EOF'
-- Set Group Replication hostgroups
INSERT INTO mysql_group_replication_hostgroups (writer_hostgroup, backup_writer_hostgroup, reader_hostgroup, offline_hostgroup, active, max_writers, writer_is_also_reader, max_transactions_behind)
VALUES (0, 1, 2, 3, 1, 6, 1, 100);

-- Load to runtime
LOAD MYSQL SERVERS TO RUNTIME;
LOAD MYSQL USERS TO RUNTIME;
LOAD MYSQL QUERY RULES TO RUNTIME;
LOAD MYSQL VARIABLES TO RUNTIME;
LOAD ADMIN VARIABLES TO RUNTIME;

-- Save to disk
SAVE MYSQL SERVERS TO DISK;
SAVE MYSQL USERS TO DISK;
SAVE MYSQL QUERY RULES TO DISK;
SAVE MYSQL VARIABLES TO DISK;
SAVE ADMIN VARIABLES TO DISK;
PROXY_EOF

echo "========================================="
echo "ProxySQL installation complete!"
echo "========================================="
echo "MySQL Port: 3306"
echo "Admin Port: 6032"
echo ""
echo "Connect to MySQL via ProxySQL:"
echo "  mysql -h $(hostname -I | awk '{print $1}') -P 3306 -u ${mysql_user} -p"
echo ""
echo "Connect to ProxySQL Admin:"
echo "  mysql -h 127.0.0.1 -P 6032 -u ${admin_user} -p"
