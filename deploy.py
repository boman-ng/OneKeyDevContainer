#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys


def main():
    print("--- One-click Deployment Script ---")

    # 1. Read env.json
    print("Reading env.json...")
    try:
        with open('env.json', 'r') as f:
            config = json.load(f)
    except FileNotFoundError:
        print("Error: env.json not found.")
        sys.exit(1)
    except json.JSONDecodeError as e:
        print(f"Error: Failed to parse env.json: {e}")
        sys.exit(1)

    # 2. Generate .env file
    print("Generating .env file...")
    try:
        with open('.env', 'w') as f:
            f.write(f"IMAGE_NAME={config['project']['image_name']}\n")
            f.write(f"CONTAINER_NAME={config['project']['container_name']}\n")
            f.write(
                f"BASE_IMAGE={config.get('base_image', 'nvidia/cuda:12.8.1-devel-ubuntu24.04')}\n"
            )
            f.write(f"USERNAME={config['user']['username']}\n")
            f.write(f"PASSWORD={config['user']['password']}\n")
            f.write(f"HOST_UID={config['user']['uid']}\n")
            f.write(f"HOST_GID={config['user']['gid']}\n")
            f.write(f"DOCKER_GID={config['docker']['gid']}\n")
            f.write(f"SSH_PORT={config['ssh']['port']}\n")
            f.write(f"TIMEZONE={config.get('timezone', 'Asia/Shanghai')}\n")
    except KeyError as e:
        print(f"Error: Missing key in env.json: {e}")
        sys.exit(1)

    # 3. Update docker-compose.yml volumes
    print("Updating docker-compose.yml volumes...")
    with open('docker-compose.yml', 'r') as f:
        content = f.read()

    volumes_block = ""
    for vol in config.get('volumes', []):
        volumes_block += f"      - {vol}\n"

    # Regex to replace content between markers
    pattern = r"(# --- VOLUMES_START ---\n)(.*?)(# --- VOLUMES_END ---)"
    if re.search(pattern, content, re.DOTALL):
        new_content = re.sub(
            pattern, f"\\1{volumes_block}      \\3", content, flags=re.DOTALL
        )
        with open('docker-compose.yml', 'w') as f:
            f.write(new_content)
    else:
        print(
            "Warning: Volume markers not found in docker-compose.yml. Skipping volume update."
        )

    # 4. Run docker-compose
    print("Building and starting container...")
    cmd = ["docker", "compose", "up", "-d", "--build"]

    # Check if 'docker compose' works, else try 'docker-compose'
    try:
        subprocess.run(
            ["docker", "compose", "version"],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except (subprocess.CalledProcessError, FileNotFoundError):
        cmd = ["docker-compose", "up", "-d", "--build"]

    try:
        subprocess.run(cmd, check=True)
        print("\nDeployment successful!")
        print(f"Container '{config['project']['container_name']}' is running.")
        print(f"SSH Port: {config['ssh']['port']}")
        print(f"User: {config['user']['username']}")
    except subprocess.CalledProcessError:
        print("\nDeployment failed.")
        sys.exit(1)


if __name__ == "__main__":
    main()
    main()
