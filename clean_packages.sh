#!/usr/bin/env bash
set -e

echo "Checking current APT cache size..."
du -sh /var/cache/apt/archives

echo "Removing cached .deb packages..."
sudo apt-get clean

echo "Removing unused dependencies..."
sudo apt-get autoremove -y

echo "Remaining APT cache size:"
du -sh /var/cache/apt/archives
echo "Cleanup complete!"
