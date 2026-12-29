#!/bin/bash
# The five small pages under the buttons of the faces, taken from the app's own page.
# Run from a copy of the project that can run the tests: FACES=1 flutter test tool/peek/peek_face_test.dart, then this.
python3 - <<'P'
from PIL import Image
for i in range(5):
    Image.open(f'peek/faces_{i}.png').convert('RGB').crop((0, 0, 780, 1280)).resize((234, 384), Image.LANCZOS).save(f'assets/faces/{i}.webp', quality=88, method=6)
P
