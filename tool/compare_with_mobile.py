"""Shows how the files that this app has in common with the one for Android differ:
here the user can choose the quality, and the best one is not limited to what a
phone can play. The rest of python/ is only for the PC.

    python tool/compare_with_mobile.py ../../tiktok-bulk-downloader-android

A correction in one of them belongs in both projects.
"""

import difflib
import pathlib
import sys

SHARED = ('app_errors', 'downloader', 'engine', 'link_fetcher', 'queue_store', 'sites',
          'ytdlp_runner')

here = pathlib.Path(__file__).resolve().parent.parent / 'python'
there = pathlib.Path(sys.argv[1]) / 'android' / 'app' / 'src' / 'main' / 'python'
different = False
for name in SHARED:
    ours, theirs = ((folder / (name + '.py')).read_text('utf-8').splitlines()
                    for folder in (here, there))
    for line in difflib.unified_diff(theirs, ours, 'mobile/' + name, 'pc/' + name, lineterm=''):
        different = True
        print(line)
print('They differ.' if different else 'All {} are the same.'.format(len(SHARED)))
