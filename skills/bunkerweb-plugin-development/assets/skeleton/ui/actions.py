def pre_render(*, db, **kwargs):
    count = db.get_job_cache_file("myplugin-refresh", "enabled-count.txt")
    return {"enabled_count": count.decode("ascii").strip() if count else "pending"}


def myplugin(**kwargs):
    return {"action": "myplugin-ready"}
