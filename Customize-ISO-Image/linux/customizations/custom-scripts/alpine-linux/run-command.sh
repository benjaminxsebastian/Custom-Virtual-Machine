#!/bin/bash

# Copyright 2023 Benjamin Sebastian
# 
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
# 
#     http://www.apache.org/licenses/LICENSE-2.0
# 
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

hostCommandFile="/home/<USER NAME>/host_command"
hostCommand=""
updateStatusFile="/home/<USER NAME>/updates_status"
temporaryUpdateStatusFile="/var/tmp/updates_run"

if [ -f "$hostCommandFile" ]; then
    IFS= read -r hostCommand < "$hostCommandFile"
fi

if [ "$hostCommand" = "--update" ]; then
    if [ -f "$temporaryUpdateStatusFile" ]; then
        echo "$(date) - Update has been run." >> "$updateStatusFile"
        rm -f "$hostCommandFile"
        rm -f "$temporaryUpdateStatusFile"
        sync
        poweroff
    else
        echo "$(date) - Running update ..." >> "$updateStatusFile"
        apk update
        apk upgrade --available
        touch "$temporaryUpdateStatusFile"
        reboot
    fi
fi
