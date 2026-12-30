"""Production server settings. gunicorn reads this file by itself."""

import os
import shutil

bind = "0.0.0.0:5000"  # noqa: S104  (inside a container, only published ports are reachable)
workers = int(os.environ.get("WEB_CONCURRENCY", "2"))
threads = int(os.environ.get("WEB_THREADS", "4"))
timeout = 30
graceful_timeout = 20  # finish running requests before stopping
keepalive = 65  # longer than the load balancer's 60 seconds, which prevents random 502 errors
control_socket_disable = True  # it would need a writable home folder
worker_tmp_dir = "/dev/shm"  # noqa: S108  (memory, because the container's disk is read-only)


# Every process counts its own requests and shares the numbers through files in this folder.
_metrics_folder = os.environ.get("PROMETHEUS_MULTIPROC_DIR")


def on_starting(server):
    """Start with an empty folder, because old files would add old numbers."""
    if _metrics_folder:
        shutil.rmtree(_metrics_folder, ignore_errors=True)
        os.makedirs(_metrics_folder)


def child_exit(server, worker):
    if _metrics_folder:
        from prometheus_client import multiprocess

        multiprocess.mark_process_dead(worker.pid)
