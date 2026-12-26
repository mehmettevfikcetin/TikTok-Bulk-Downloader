"""The folder that the videos are saved in."""

import os
import re
import shutil
import tempfile

# What may follow a name that was taken already.
_COPY_RE = re.compile(r'\s*\(\d+\)$')
_MUSIC = ('.m4a', '.mp3')
_UNFINISHED = '.part'


class Storage:
    """What downloader.py calls a `storage_helper`."""

    def __init__(self, folder, others=()):
        """`others` are folders that were used before."""
        self.folder = folder
        self._others = others

    def try_out(self):
        """Raises if nothing can be saved here."""
        os.makedirs(self.folder, exist_ok=True)
        with tempfile.TemporaryFile(dir=self.folder):
            pass

    def copy_to_media_store(self, path, name):
        """Moves a finished file here. It never takes the place of another one."""
        os.makedirs(self.folder, exist_ok=True)
        base, extension = os.path.splitext(name)
        # It may come from another drive, and then moving is copying. Nobody shall
        # see half a video under its name.
        waiting = os.path.join(self.folder, name + _UNFINISHED)
        try:
            shutil.move(path, waiting)
            target, copy = os.path.join(self.folder, name), 0
            while os.path.exists(target):
                copy += 1
                target = os.path.join(self.folder, '{} ({}){}'.format(base, copy, extension))
            os.rename(waiting, target)
        except OSError:
            if os.path.exists(path) and os.path.exists(waiting):
                os.remove(waiting)
            raise
        return target

    def list_existing_ids(self):
        """The ids of the videos that are here, however they came: also those of
        version 1 of this program, which named its files in the same way."""
        return sorted({video_id for _, video_id in self._saved(self.folder)})

    def find(self, video_id):
        """The file of a post, or the first of its pictures; None if it is gone.
        The list on screen may have been saved before another folder was chosen."""
        for folder in (self.folder, *self._others):
            for name, found in sorted(self._saved(folder)):
                if found == video_id:
                    return os.path.join(folder, name)
        return None

    @staticmethod
    def _saved(folder):
        try:
            names = os.listdir(folder)
        except OSError:
            return
        for name in names:
            base, extension = os.path.splitext(name)
            before, _, video_id = _COPY_RE.sub('', base).rpartition('_')
            # Of a photo post on TikTok, whose ids are numbers, the music alone
            # does not count: its pictures are still to be downloaded.
            music_only = extension.lower() in _MUSIC and video_id.isdigit()
            if before and video_id and extension != _UNFINISHED and not music_only:
                yield name, video_id
