#!/bin/sh

# Copyright 2026 Benjamin Sebastian
# 
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
# 
#     https://www.apache.org/licenses/LICENSE-2.0
# 
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

if [ -z "$1" ]
then
    echo "Command NOT specified!"
else
    hyperVKeyValuePairsPoolFile="/var/lib/hyperv/.kvp_pool_0"
    virtualMachineManagerIPAddressAndListenerPortFile="/etc/host_ip_address_and_listener_port"
    virtualBoxListenerPortFile="/var/tmp/host_listener_port"
    hostIPAddress=$(ip route | awk '$1 == "default" { print $3; exit }')
    hostListenerPort=""

    if [ -f "$hyperVKeyValuePairsPoolFile" ]; then
        hostListenerPort=$(strings "$hyperVKeyValuePairsPoolFile" | awk '/^HostListenerPort$/{getline; print}')
    elif [ -f "$virtualMachineManagerIPAddressAndListenerPortFile" ]; then
        IFS= read -r hostIPAddressAndListenerPort < $virtualMachineManagerIPAddressAndListenerPortFile || [[ -n "$hostIPAddressAndListenerPort" ]]
        hostIPAddress="${hostIPAddressAndListenerPort%:*}"
        hostListenerPort="${hostIPAddressAndListenerPort##*:}"
    elif [ -f "$virtualBoxListenerPortFile" ]; then
        IFS= read -r hostListenerPort < $virtualBoxListenerPortFile || [[ -n "$hostListenerPort" ]]
    fi

    if [ -z "$hostIPAddress" ]
    then
        echo "Host IP address NOT specified!"
    elif [ -z "$hostListenerPort" ]
    then
        echo "Host Ncat listener port NOT specified!"
    else
        echo "Connecting to host at ${hostIPAddress}:${hostListenerPort} ..."
        if ! nc -z -w3 "$hostIPAddress" "$hostListenerPort" 2>/dev/null; then
            echo "Error connecting to host at ${hostIPAddress}:${hostListenerPort}."
        else
            echo "WARNING: This will wipe this virtual machine immediately."
            echo ""
            printf "Are you sure? (Y/N): "
            read -r answer
            echo ""
            if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
                if [ "$1" = "reimage" ] || [ "$answer" = "REIMAGE" ]; then
                    echo "Initiating host-side reimaging ..."        
                    # Force system sync to finish writing log dumps
                    sync
                    echo "Reimage: $(hostname)" | socat - TCP4:${hostIPAddress}:${hostListenerPort}
                elif [ "$1" = "update" ] || [ "$answer" = "UPDATE" ]; then
                    echo "Initiating host-side updating ..."        
                    # Force system sync to finish writing log dumps
                    sync
                    echo "Update: $(hostname)" | socat - TCP4:${hostIPAddress}:${hostListenerPort}
                else
                    echo "Unknown command: $1. Image rebuild aborted."
                fi
            else
                echo "Image rebuild aborted."
            fi
        fi
    fi
fi
echo ""
read -p "Press [Enter] to continue ..."
