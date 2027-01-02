#!/bin/bash
# The recitation model that ships inside the app: «الفوري برو» (Abdou/quran-asr-small, MIT, 36 MB), by his word of
# 2027-01-01 («يدخل داخل التطبيق»), so nobody is asked to bring anything when he enters «سمّع». The lighter «الفوري»
# is the one that is downloaded now. Brought from his own Cloudflare store, and taken only if it is the very same file.
set -e
cd "$(dirname "$0")/.."
mkdir -p assets/asr
U=https://kalima.tibyanalquran.com/asr/max
T=$(mktemp)
for i in 00 01 02 03 04 05 06 07 08 09 10; do
  curl -fsSL --retry 5 --retry-delay 3 "$U/model.int8.onnx.$i" >> "$T"
done
mv "$T" assets/asr/model.int8.onnx
curl -fsSL --retry 5 --retry-delay 3 -o assets/asr/tokens.txt "$U/tokens.txt"
chmod 644 assets/asr/model.int8.onnx assets/asr/tokens.txt
rm -f assets/asr/silero_vad.onnx
PY=$(command -v python3 || command -v python)
"$PY" - <<'CHECK'
import hashlib
want = {
    'model.int8.onnx': '88f9df290d57b8890275d79187b77515aeeb12626a42bc76cbd0f8bfcaff00f0',
    'tokens.txt': '75b53814499cee84a07c7b7a318524d30bcaf84273c0f8b28a04176023e8c74f',
}
for n, h in want.items():
    assert hashlib.sha256(open('assets/asr/' + n, 'rb').read()).hexdigest() == h, n + ' is not the file that was tested'
print('the model inside the app is whole')
CHECK
ls -la assets/asr
