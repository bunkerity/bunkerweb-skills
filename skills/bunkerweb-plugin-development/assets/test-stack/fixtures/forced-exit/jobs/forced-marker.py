import logging
import sys
from pathlib import Path
from uuid import UUID

from jobs import Job

logger = logging.getLogger("FORCED-MARKER")
# Write "<2|3> <canonical UUID>" to arm one run. A failed cache write leaves it armed for retry.
control = Path("/tmp/forced-marker.next")
try:
    if not control.exists():
        sys.exit(0)
    code, token = control.read_text().split()
    if code not in {"2", "3"} or str(UUID(token)) != token:
        raise ValueError("expected exit code and canonical UUID")
    job = Job(logger, __file__)
    if not job.restore_ok:
        raise RuntimeError("could not restore fixture cache")
    ok, message = job.cache_file("marker.txt", (token + "\n").encode())
    if not ok:
        raise RuntimeError(message)
    control.unlink()
    logger.warning("marker=%s exit=%s", token, code)
except Exception:
    logger.exception("Could not execute forced marker")
    sys.exit(2)

sys.exit(int(code))
