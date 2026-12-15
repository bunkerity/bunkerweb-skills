import logging
import os
import sys

from jobs import Job

logger = logging.getLogger("MYPLUGIN-REFRESH")
changed = False
try:
    job = Job(logger, __file__)
    if not job.restore_ok:
        raise RuntimeError("could not restore job cache")
    services = os.environ.get("SERVER_NAME", "").split()
    if os.environ.get("MULTISITE") == "yes":
        enabled = [site for site in services if os.environ.get(f"{site}_USE_MYPLUGIN") == "yes"]
    else:
        enabled = services[:1] if os.environ.get("USE_MYPLUGIN") == "yes" else []
    outputs = {"enabled-count.txt": str(len(enabled)), "enabled-services.txt": " ".join(sorted(enabled))}
    for name, value in outputs.items():
        content = (value + "\n").encode()
        target = job.job_path / name
        stored = job.db.get_job_cache_file(job.job_name, name, plugin_id=job.job_path.name)
        if stored == content and target.is_file() and target.read_bytes() == content:
            continue
        ok, message = job.cache_file(name, content)
        # A failed database update can still leave new contents on disk.
        changed = changed or ok or (target.is_file() and target.read_bytes() == content)
        if not ok:
            raise RuntimeError(message)
except Exception:
    logger.exception("Could not refresh service summary")
    sys.exit(3 if changed else 2)

result = 1 if changed else 0
logger.info("Service summary exit=%d", result)
sys.exit(result)
