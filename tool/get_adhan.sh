#!/bin/bash
# Brings the openings of the adhan voices from the library branch into the build.
L=https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/library/adhan
mkdir -p assets/adhan
for id in mulla hadrawi fida abbas afifi kamal najdi afasy qatami; do
  for ext in mp3 caf; do
    curl -fsSL --retry 3 -o assets/adhan/$id.$ext $L/clip/$id.$ext || { rm -f assets/adhan/$id.$ext; echo "adhan missing: $id.$ext"; }
  done
done
ls -la assets/adhan | head -30
python3 tool/slim_assets.py
python3 tool/pack_fonts.py
