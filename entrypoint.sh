#!/bin/bash
set -e

# Get host UID/GID and Docker GID from environment variables
HOST_UID=${HOST_UID:-1000}
HOST_GID=${HOST_GID:-1000}
DOCKER_GID=${DOCKER_GID:-999} 
USERNAME=${USERNAME:-wubw}
DEFAULT_PASSWORD=${PASSWORD:-beta2025}

echo "--- Container Entrypoint Start ---"
echo "Target User: $USERNAME"
echo "Host UID/GID: $HOST_UID:$HOST_GID"
echo "Docker GID: $DOCKER_GID"
echo "------------------------------------"

# Create user and group matching the host
if ! getent group $HOST_GID &>/dev/null; then
    echo "Creating group $USERNAME with GID $HOST_GID"
    groupadd -g $HOST_GID $USERNAME
else
    echo "Group with GID $HOST_GID already exists. Skipping group creation."
fi

if ! id -u $USERNAME &>/dev/null; then
    echo "Creating user $USERNAME with UID $HOST_UID and GID $HOST_GID"
    useradd -s /bin/bash -u $HOST_UID -g $HOST_GID -N -m $USERNAME
else
    echo "User $USERNAME already exists. Ensuring correct UID/GID."
    usermod -u $HOST_UID $USERNAME
    usermod -g $HOST_GID $USERNAME
fi

# Set password for user
echo "Setting password for $USERNAME..."
echo "$USERNAME:$DEFAULT_PASSWORD" | chpasswd
echo "!!! Password set to '$DEFAULT_PASSWORD'. Please change it after login. !!!"

# Grant passwordless sudo
if command -v sudo &>/dev/null; then
    echo "Setting up passwordless sudo for $USERNAME"
    echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USERNAME
    chmod 0440 /etc/sudoers.d/$USERNAME
else
    echo "Warning: 'sudo' command not found. Skipping sudo setup."
fi

# Handle Docker GID mapping
echo "Mapping Docker GID $DOCKER_GID..."
DOCKER_GROUP_NAME=""

if grep -q -E "^[^:]*:x:$DOCKER_GID:" /etc/group; then
    DOCKER_GROUP_NAME=$(grep -E "^[^:]*:x:$DOCKER_GID:" /etc/group | cut -d: -f1)
    echo "Group with GID $DOCKER_GID already exists, name is: $DOCKER_GROUP_NAME"
else
    DOCKER_GROUP_NAME=docker
    echo "Creating group $DOCKER_GROUP_NAME with GID $DOCKER_GID"
    if ! groupadd -g $DOCKER_GID $DOCKER_GROUP_NAME; then
        echo "Critical error: Could not create group for GID $DOCKER_GID." >&2
        exit 1
    fi
fi

if ! id -nG "$USERNAME" | grep -qw "$DOCKER_GROUP_NAME"; then
    echo "Adding user $USERNAME to group $DOCKER_GROUP_NAME (GID $DOCKER_GID)"
    usermod -aG $DOCKER_GROUP_NAME $USERNAME
else
    echo "User $USERNAME is already in group $DOCKER_GROUP_NAME (GID $DOCKER_GID)"
fi

# Start services
if [ -f /usr/sbin/sshd ]; then
    echo "Starting SSH daemon..."
    /usr/sbin/sshd
fi

echo "------------------------------------"
echo "Container setup complete. Keeping container alive."
echo "------------------------------------"

# Keep container alive
tail -f /dev/null
