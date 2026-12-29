"""One tool at a time in a file that several of them write to (All_NPC_Constant_Data.json, Interactables_Data.json)."""
import contextlib
import os
import time


@contextlib.contextmanager
def alone(path, patience=60):
    lock, start = str(path) + ".lock", time.time()
    while True:
        try:
            os.close(os.open(lock, os.O_CREAT | os.O_EXCL))
            break
        except (FileExistsError, PermissionError):
            if time.time() - start > patience:
                raise SystemExit("%s is still there: delete it if no tool is running" % lock)
            time.sleep(0.1)
    try:
        yield
    finally:
        os.remove(lock)
