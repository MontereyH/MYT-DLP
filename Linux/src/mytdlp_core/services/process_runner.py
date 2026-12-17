"""Subprocess runner with PATH injection, concurrent pipe draining, streaming, and process-group cancellation."""

from __future__ import annotations

import os
import signal
import subprocess
import threading
from dataclasses import dataclass
from typing import Callable, Protocol, Sequence


class ProcessCancelledError(Exception):
    """Raised when a subprocess is cancelled via its cancel event."""


@dataclass(frozen=True)
class ProcessResult:
    exit_code: int
    stdout: str
    stderr: str


class ProcessRunnerProtocol(Protocol):
    def run_capturing_output(
        self,
        executable: str,
        arguments: Sequence[str],
        bin_directory: str,
        cancel_event: threading.Event | None = None,
    ) -> ProcessResult: ...

    def run_streaming(
        self,
        executable: str,
        arguments: Sequence[str],
        bin_directory: str,
        on_line: Callable[[str], None],
        cancel_event: threading.Event | None = None,
    ) -> int: ...


def _build_env(bin_directory: str) -> dict[str, str]:
    env = os.environ.copy()
    existing_path = env.get("PATH", "")
    env["PATH"] = f"{bin_directory}:{existing_path}" if existing_path else bin_directory
    env["PYTHONUNBUFFERED"] = "1"
    env["PYTHONIOENCODING"] = "utf-8"
    return env


def _terminate_process_group(proc: subprocess.Popen[str]) -> None:
    if proc.poll() is not None:
        return
    try:
        os.killpg(proc.pid, signal.SIGTERM)
    except OSError:
        try:
            proc.terminate()
        except OSError:
            return
    try:
        proc.wait(timeout=2.0)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except OSError:
            try:
                proc.kill()
            except OSError:
                pass


class ProcessRunner:
    def run_capturing_output(
        self,
        executable: str,
        arguments: Sequence[str],
        bin_directory: str,
        cancel_event: threading.Event | None = None,
    ) -> ProcessResult:
        if cancel_event is not None and cancel_event.is_set():
            raise ProcessCancelledError("Process cancelled before start.")

        proc = subprocess.Popen(
            [executable, *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            env=_build_env(bin_directory),
            start_new_session=True,
        )

        stdout_chunks: list[str] = []
        stderr_chunks: list[str] = []

        def _drain(pipe, target: list[str]) -> None:
            if pipe is None:
                return
            try:
                for chunk in iter(lambda: pipe.read(4096), ""):
                    target.append(chunk)
            finally:
                try:
                    pipe.close()
                except OSError:
                    pass

        t_out = threading.Thread(target=_drain, args=(proc.stdout, stdout_chunks), daemon=True)
        t_err = threading.Thread(target=_drain, args=(proc.stderr, stderr_chunks), daemon=True)
        t_out.start()
        t_err.start()

        while proc.poll() is None:
            if cancel_event is not None and cancel_event.is_set():
                _terminate_process_group(proc)
                t_out.join(timeout=1.0)
                t_err.join(timeout=1.0)
                raise ProcessCancelledError("Process cancelled.")
            try:
                proc.wait(timeout=0.1)
            except subprocess.TimeoutExpired:
                continue

        t_out.join(timeout=2.0)
        t_err.join(timeout=2.0)
        return ProcessResult(
            exit_code=proc.returncode or 0,
            stdout="".join(stdout_chunks),
            stderr="".join(stderr_chunks),
        )

    def run_streaming(
        self,
        executable: str,
        arguments: Sequence[str],
        bin_directory: str,
        on_line: Callable[[str], None],
        cancel_event: threading.Event | None = None,
    ) -> int:
        if cancel_event is not None and cancel_event.is_set():
            raise ProcessCancelledError("Process cancelled before start.")

        proc = subprocess.Popen(
            [executable, *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            bufsize=1,
            env=_build_env(bin_directory),
            start_new_session=True,
        )

        # Monitor cancellation in a background watcher so blocking readline() unblocks promptly
        watcher_stop = threading.Event()

        def _watch_cancel() -> None:
            if cancel_event is None:
                return
            while not watcher_stop.is_set() and proc.poll() is None:
                if cancel_event.wait(timeout=0.1):
                    _terminate_process_group(proc)
                    return

        watcher = threading.Thread(target=_watch_cancel, daemon=True)
        if cancel_event is not None:
            watcher.start()

        try:
            if proc.stdout is not None:
                for raw_line in proc.stdout:
                    if cancel_event is not None and cancel_event.is_set():
                        _terminate_process_group(proc)
                        raise ProcessCancelledError("Process cancelled.")
                    on_line(raw_line.rstrip("\r\n"))
            exit_code = proc.wait()
            if cancel_event is not None and cancel_event.is_set():
                raise ProcessCancelledError("Process cancelled.")
            return exit_code
        finally:
            watcher_stop.set()
            if proc.stdout is not None:
                try:
                    proc.stdout.close()
                except OSError:
                    pass


DEFAULT_PROCESS_RUNNER = ProcessRunner()
