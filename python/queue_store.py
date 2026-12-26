"""The download list on disk: the videos, what became of each and which are
still waiting.

It is written after every video, so that the queue can go on after the app was
closed, killed or updated. The app and the download service both read it, from
different threads.
"""

import json
import os
import sqlite3
import threading

_SCHEMA = '''
CREATE TABLE IF NOT EXISTS videos (
    position INTEGER PRIMARY KEY,
    id TEXT NOT NULL UNIQUE,
    url TEXT NOT NULL,
    title TEXT NOT NULL,
    thumbnail TEXT NOT NULL,
    duration INTEGER NOT NULL,
    status TEXT,   -- how the last attempt ended, NULL before that
    error TEXT,
    turn INTEGER,  -- place among the waiting videos, NULL when not waiting
    selected INTEGER NOT NULL DEFAULT 1,  -- whether the user chose it for the queue
    item INTEGER,  -- which video of a post with several, NULL when there is one
    qualities TEXT  -- see link_fetcher.py, as JSON; NULL when they are not known
);
CREATE TABLE IF NOT EXISTS settings (name TEXT PRIMARY KEY, value TEXT);
-- What was saved in which quality, also of earlier lists. 0 is the best.
CREATE TABLE IF NOT EXISTS saved (id TEXT, quality INTEGER, PRIMARY KEY (id, quality));
'''

_STOP_REASON = 'stop_reason'
_BEGUN = 'begun'  # whether the list was ever started
_QUALITY = 'quality'  # the most lines that the user wants, None for any
_SEEN = 'seen'  # whether the app has shown it since it was over

_default = None
_default_lock = threading.Lock()


def default():
    """The list of this app. On Android HOME is its private files folder."""
    global _default
    with _default_lock:
        if _default is None:
            _default = QueueStore(os.path.join(os.path.expandvars('$HOME'), 'queue.db'))
        return _default


class QueueStore:
    def __init__(self, path):
        self._lock = threading.RLock()
        try:
            self._db = self._open(path)
        except sqlite3.DatabaseError as e:
            # The subclasses mean something else, such as a full disk.
            if type(e) is not sqlite3.DatabaseError:
                raise
            print('[queue] starting over, the saved list is damaged: {}'.format(e))
            for suffix in ('', '-wal', '-shm'):
                if os.path.exists(path + suffix):
                    os.remove(path + suffix)
            self._db = self._open(path)

    @staticmethod
    def _open(path):
        db = sqlite3.connect(path, check_same_thread=False)
        try:
            db.row_factory = sqlite3.Row
            # Survives a crash of the app without waiting for the disk each time.
            db.execute('PRAGMA journal_mode=WAL')
            db.execute('PRAGMA synchronous=NORMAL')
            db.executescript(_SCHEMA)
            columns = [row['name'] for row in db.execute('PRAGMA table_info(videos)')]
            if 'selected' not in columns:
                db.execute('ALTER TABLE videos ADD COLUMN selected INTEGER NOT NULL DEFAULT 1')
            if 'item' not in columns:
                db.execute('ALTER TABLE videos ADD COLUMN item INTEGER')
            if 'qualities' not in columns:
                db.execute('ALTER TABLE videos ADD COLUMN qualities TEXT')
        except BaseException:
            db.close()
            raise
        return db

    def close(self):
        with self._lock:
            self._db.close()

    # -- changing the list --------------------------------------------------

    def replace(self, videos):
        """A new list. Nothing waits until `start`."""
        with self._lock, self._db:
            self._clear()
            self._db.executemany(
                'INSERT OR IGNORE INTO videos'
                ' (position, id, url, title, thumbnail, duration, item, qualities)'
                ' VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                ((i, v['id'] or v['url'], v['url'], v['title'], v['thumbnail'], v['duration'],
                  v.get('item'), None if v.get('qualities') is None else json.dumps(v['qualities']))
                 for i, v in enumerate(videos)))

    def clear(self):
        """No list any more. The files that were saved are not touched."""
        with self._lock, self._db:
            self._clear()

    def _clear(self):
        self._db.execute('DELETE FROM videos')
        for name in (_STOP_REASON, _BEGUN, _SEEN, _QUALITY):
            self._set(name, None)

    def start(self, ids=None, quality=None):
        """The videos with these ids, or all, wait again in the order of the list.
        The others keep their results but are no longer part of the queue."""
        with self._lock, self._db:
            if ids is None:
                self._db.execute('UPDATE videos SET selected = 1')
            else:
                self._db.execute('UPDATE videos SET selected = 0, turn = NULL')
                self._db.executemany(
                    'UPDATE videos SET selected = 1 WHERE id = ?', ((i,) for i in ids))
            self._db.execute(
                'UPDATE videos SET turn = position, status = NULL, error = NULL WHERE selected')
            self._set(_STOP_REASON, None)
            self._set(_BEGUN, '1')
            self._set(_QUALITY, quality)

    def retry_failed(self):
        """The failed videos wait again; the others stay as they are."""
        with self._lock, self._db:
            self._requeue_failed()
            self._set(_STOP_REASON, None)

    def resume(self):
        """Goes on with what is waiting. If the queue had stopped by itself, its
        failed videos wait again too: last, so that they cannot keep the others
        from being tried."""
        with self._lock, self._db:
            if self.setting(_STOP_REASON) is None:
                return
            self._requeue_failed()
            self._set(_STOP_REASON, None)

    def _requeue_failed(self):
        last = self._value('SELECT COALESCE(MAX(turn), 0) FROM videos')
        self._db.execute(
            "UPDATE videos SET turn = ? + 1 + position, status = NULL, error = NULL"
            " WHERE status = 'error' AND selected", (last,))

    def cancel(self):
        """Nothing waits any more. The results stay."""
        with self._lock, self._db:
            self._db.execute('UPDATE videos SET turn = NULL')
            self._set(_STOP_REASON, None)
            # Whoever cancels a list knows how it ended.
            self._set(_SEEN, '1')

    def finish(self, video_id, status, error=None):
        with self._lock, self._db:
            self._db.execute(
                'UPDATE videos SET status = ?, error = ?, turn = NULL WHERE id = ?',
                (status, error, video_id))
            self._set(_SEEN, None)

    def remember_qualities(self, video_id, qualities):
        """In which qualities a video is there now."""
        with self._lock, self._db:
            self._db.execute('DELETE FROM saved WHERE id = ?', (video_id,))
            self._db.executemany(
                'INSERT INTO saved (id, quality) VALUES (?, ?)',
                ((video_id, quality) for quality in {q or 0 for q in qualities}))

    def saved_qualities(self, video_id):
        """In which qualities a video was saved, None for the best. That is also
        what it counts as when it is from before there was a choice."""
        with self._lock:
            rows = self._db.execute(
                'SELECT quality FROM saved WHERE id = ?', (video_id,)).fetchall()
        return {row['quality'] or None for row in rows} or {None}

    def stopped(self, reason):
        """Notes the error code that made the queue stop by itself."""
        self.remember(_STOP_REASON, reason)

    def remember(self, name, value):
        with self._lock, self._db:
            self._set(name, value)

    # -- reading it ---------------------------------------------------------

    def load(self, opening=False, running=False):
        """Everything the app shows, as JSON.

        A list that is over has served its purpose: when the app is `opening`
        and has shown how it ended before, the list is dropped. One that still
        has videos waiting is what the queue goes on with, and stays.
        """
        with self._lock, self._db:
            if not running and self._is_over():
                if opening and self.setting(_SEEN):
                    self._clear()
                else:
                    self._set(_SEEN, '1')
            videos = self._db.execute(
                'SELECT id, url, title, thumbnail, duration, status, error, selected, qualities'
                ' FROM videos ORDER BY position').fetchall()
            return json.dumps({
                'videos': [
                    {**dict(v), 'qualities': json.loads(v['qualities'] or 'null')} for v in videos],
                'waiting': self.waiting_count(),
                'stopReason': self.stop_reason(),
            })

    def _is_over(self):
        begun = self.setting(_BEGUN) or self._value('SELECT COUNT(status) FROM videos')
        return bool(begun) and not self.waiting_count()

    def waiting(self):
        with self._lock:
            return self._db.execute(
                'SELECT id, url, title, item FROM videos WHERE turn IS NOT NULL ORDER BY turn'
            ).fetchall()

    def waiting_count(self):
        return self._value('SELECT COUNT(turn) FROM videos')

    def total(self):
        """How many videos the queue has, finished or not."""
        return self._value('SELECT COUNT(*) FROM videos WHERE selected')

    def count(self, status):
        return self._value('SELECT COUNT(*) FROM videos WHERE selected AND status = ?', status)

    def video(self, video_id):
        with self._lock:
            return self._db.execute(
                'SELECT id, url, title, status, item FROM videos WHERE id = ?', (video_id,)).fetchone()

    def quality(self):
        chosen = self.setting(_QUALITY)
        return chosen and int(chosen)

    def stop_reason(self):
        return self.setting(_STOP_REASON)

    def setting(self, name):
        return self._value('SELECT value FROM settings WHERE name = ?', name)

    def _value(self, query, *values):
        with self._lock:
            row = self._db.execute(query, values).fetchone()
            return row[0] if row else None

    def _set(self, name, value):
        self._db.execute(
            'INSERT OR REPLACE INTO settings (name, value) VALUES (?, ?)', (name, value))
