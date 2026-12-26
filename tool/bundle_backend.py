"""Puts together what the app needs to download: its own Python with yt-dlp, and
FFmpeg. The build of the app takes it from build/backend (windows/CMakeLists.txt).

    python tool/bundle_backend.py --ffmpeg path/to/ffmpeg.exe

Run it with the Python that the app shall have: that one is copied, without what
the app does not use. It has to be the version in .github/workflows.
"""

import argparse
import compileall
import pathlib
import shutil
import subprocess
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / 'build' / 'backend'
VERSION = (3, 12)

# Windows, tests, editors and installers of Python. Anything else stays, since a
# later yt-dlp may need it.
UNUSED = {
    'test', 'idlelib', 'tkinter', 'turtledemo', 'turtle.py', 'ensurepip', 'lib2to3',
    'pydoc_data', 'venv', 'msilib', 'site-packages', '__pycache__', 'config', 'distutils'}
UNUSED_LIBRARIES = ('_test', '_ctypes_test', '_tkinter', 'tcl', 'tk', '_msi', 'winsound')


def main():
    options = argparse.ArgumentParser()
    options.add_argument('--ffmpeg', type=pathlib.Path, required=True)
    options = options.parse_args()
    if sys.version_info[:2] != VERSION:
        sys.exit('This has to be run with Python {}.{}'.format(*VERSION))

    shutil.rmtree(TARGET, ignore_errors=True)
    TARGET.mkdir(parents=True)
    home = pathlib.Path(sys.base_prefix)
    name = 'python{}{}'.format(*VERSION)

    for file in ('python.exe', name + '.dll', 'python3.dll', 'vcruntime140.dll',
                 'vcruntime140_1.dll', 'LICENSE.txt'):
        shutil.copy2(home / file, TARGET / file.replace('LICENSE', 'PYTHON-LICENSE'))
    (TARGET / 'DLLs').mkdir()
    for file in (home / 'DLLs').iterdir():
        if file.suffix in ('.pyd', '.dll') and not file.name.startswith(UNUSED_LIBRARIES):
            shutil.copy2(file, TARGET / 'DLLs')

    library = TARGET / 'library'
    shutil.copytree(home / 'Lib', library, ignore=lambda folder, names: (
        UNUSED.intersection(names) if pathlib.Path(folder) == home / 'Lib'
        else {'__pycache__', 'test', 'tests'}.intersection(names)))
    keep_compiled(library)
    with zipfile.ZipFile(TARGET / (name + '.zip'), 'w', zipfile.ZIP_DEFLATED) as z:
        for file in sorted(library.rglob('*')):
            if file.is_file():
                z.write(file, file.relative_to(library))
    shutil.rmtree(library)

    packages = TARGET / 'packages'
    subprocess.run(
        [sys.executable, '-m', 'pip', 'install', '--quiet', '--disable-pip-version-check',
         '--no-compile', '--target', packages, '-r', ROOT / 'python' / 'requirements.txt'],
        check=True)
    for extra in ('bin', 'share'):
        shutil.rmtree(packages / extra, ignore_errors=True)
    shutil.rmtree(packages / 'Cryptodome' / 'SelfTest', ignore_errors=True)
    # As a package, yt-dlp would trust this list alone and not also what the user
    # or their antivirus program has added to Windows. main.py puts them together.
    shutil.move(packages / 'certifi' / 'cacert.pem', TARGET)
    for left in packages.glob('certifi*'):
        shutil.rmtree(left)
    keep_compiled(packages)

    # With this file Python looks nowhere else, whatever the PC has installed.
    # `app` is the folder python/ of this project.
    (TARGET / (name + '._pth')).write_text(
        '\n'.join([name + '.zip', 'DLLs', 'packages', 'app']) + '\n')
    shutil.copy2(options.ffmpeg, TARGET / 'ffmpeg.exe')

    size = sum(file.stat().st_size for file in TARGET.rglob('*') if file.is_file())
    print('{}: {:.0f} MB'.format(TARGET, size / 1024 / 1024))


def keep_compiled(folder):
    """Compiled code starts at once and is all that is needed."""
    if not compileall.compile_dir(folder, quiet=1, legacy=True, stripdir=folder, workers=0):
        print('Some files of {} could not be compiled'.format(folder))
    for file in folder.rglob('*.py'):
        if file.with_suffix('.pyc').exists():
            file.unlink()


if __name__ == '__main__':
    main()
