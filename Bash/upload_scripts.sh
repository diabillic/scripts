rsync -avP --delete --exclude "plex/Library/Application Support/Plex Media Server/Metadata" --exclude "plex/Library/Application Support/Plex Media Server/Cache/PhotoTranscoder" --exclude "plex/Library/Application Support/Plex Media Server/Media/localhost" --exclude "jellyfin/metadata" $HOME/docker/ user@nas.example.com:/volume1/NAS_Data/Backups -v

#rclone sync /volume1/NAS_Data/ gdrive: --fast-list --ignore-errors --min-age 1h --copy-links -v

rclone copy gphotos: /volume1/NAS_Data/Pictures/GPhotos/ --fast-list --ignore-errors --copy-links --tpslimit 1 -v