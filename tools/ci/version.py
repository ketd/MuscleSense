"""Require Android and both iOS configurations to use the same version."""
import os
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
gradle = (root / 'android/app/build.gradle.kts').read_text()
project = (root / 'ios/MuscleSense.xcodeproj/project.pbxproj').read_text()


def shared_value(android_key, ios_key, pattern):
    android = re.findall(rf'^\s*{android_key}\s*=\s*"?({pattern})"?\s*$', gradle, re.M)
    ios = re.findall(rf'^\s*{ios_key}\s*=\s*({pattern});\s*$', project, re.M)
    if len(android) != 1 or ios != android * 2:
        raise SystemExit(f'Inconsistent {android_key} {android} / {ios_key} {ios}')
    return android[0]


version = shared_value('versionName', 'MARKETING_VERSION', r'\d+\.\d+\.\d+')
build = shared_value('versionCode', 'CURRENT_PROJECT_VERSION', r'\d+')
tag = os.getenv('GITHUB_REF', '')
if tag.startswith('refs/tags/') and tag != f'refs/tags/v{version}':
    raise SystemExit(f'Expected tag v{version}, got {tag}')
print(version, build)
