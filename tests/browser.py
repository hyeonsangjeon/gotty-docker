#!/usr/bin/env python3
"""Exercise a local GoTTY image in Chrome and optionally capture the reconnect demo."""

import argparse
import os
import re
import secrets
import subprocess
import time
from contextlib import contextmanager
from pathlib import Path

from playwright.sync_api import expect, sync_playwright


def docker(*args, check=True, env=None):
    return subprocess.run(
        ["docker", *args], text=True, capture_output=True, check=check, env=env, timeout=20
    ).stdout.strip()


def wait_for(description, probe):
    deadline = time.monotonic() + 12
    while time.monotonic() < deadline:
        if result := probe():
            return result
        time.sleep(0.15)
    raise AssertionError(f"Timed out waiting for {description}")


@contextmanager
def server(browser, image, mode):
    password = secrets.token_hex(16) if mode == "tmux" else ""
    auth = ["-e", "GOTTY_USER=browser", "-e", "GOTTY_PASSWORD"] if password else []
    cid = docker(
        "run", "-d", "--init", "--pull=never", "-p", "127.0.0.1::8080",
        "--cap-drop=ALL", "--security-opt=no-new-privileges", "--health-interval=1s",
        "-e", f"GOTTY_MODE={mode}", *auth, image, env=os.environ | {"GOTTY_PASSWORD": password},
    )
    try:
        health = ("inspect", "-f", "{{.State.Health.Status}}", cid)
        wait_for("healthy GoTTY", lambda: docker(*health) == "healthy")
        url = "http://" + docker("port", cid, "8080/tcp")
        auth = {"username": "browser", "password": password, "origin": url} if password else None
        errors = []
        with browser.new_context(viewport={"width": 720, "height": 405}, http_credentials=auth) as ctx:
            ctx.on("weberror", lambda event: errors.append(event.error))
            yield cid, ctx, url
        assert not errors, errors
    finally:
        docker("rm", "-f", cid)


def open_terminal(ctx, url, permission):
    page = ctx.new_page()
    response = page.goto(url, timeout=12000)
    assert response.ok, response.status
    expect(page.get_by_text(permission, exact=True)).to_be_visible()
    expect(page.locator(".xterm-screen")).to_be_visible()
    expect(page.get_by_role("alert")).to_be_hidden()
    return page


def monitor_state(cid, attached, since=-1):
    def read():
        output = docker(
            "exec", cid, "tmux", "display-message", "-pt", "monitor:",
            "#{session_attached} #{pane_id} #{pane_pid}", ";", "capture-pane", "-pt", "monitor:",
            check=False,
        )
        info = re.match(r"(\d+) (%\d+ \d+)\n", output)
        clock = re.search(r"Run ([0-9a-f]{8})\s+Elapsed (\d+)s", output)
        if info and int(info[1]) == attached and clock and int(clock[2]) > since:
            return info[2], clock[1], int(clock[2])

    return wait_for(f"live monitor with {attached} client(s)", read)


def watch(cid, ctx, url, frames, phase):
    page = open_terminal(ctx, url, "Read only")
    monitor_state(cid, 1)
    expect(page.get_by_role("button", name="Display")).to_have_attribute("aria-expanded", "false")
    expect(page.locator(".xterm-overlay")).to_be_hidden()
    if frames:
        images = []
        for i in range(1, 4):
            if i > 1:
                time.sleep(1)
            images.append(page.screenshot(path=frames / f"{phase}-{i}.png"))
        assert len(set(images)) == 3, "Monitor stopped updating"
    else:
        screen = page.locator(".xterm-screen")
        initial = screen.screenshot()
        wait_for("visible monitor updates", lambda: screen.screenshot() != initial)
    return page, monitor_state(cid, 1)


def check_display(page):
    page.set_viewport_size({"width": 320, "height": 640})
    header = page.get_by_role("banner")
    assert header.evaluate("bar => bar.scrollWidth <= bar.clientWidth && bar.clientWidth <= 320")
    display = header.get_by_role("button", name="Display")
    expect(display).to_be_in_viewport(ratio=1)
    display.press("Enter")
    expect(display).to_have_attribute("aria-expanded", "true")
    page.keyboard.press("Tab")
    page.keyboard.press("Tab")
    page.keyboard.press("Enter")
    expect(header.get_by_role("button", name="Dracula")).to_have_attribute("aria-pressed", "true")
    page.keyboard.press("Escape")
    expect(display).to_have_attribute("aria-expanded", "false")
    expect(display).to_be_focused()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image")
    parser.add_argument("--frames", type=Path)
    args = parser.parse_args()
    with sync_playwright() as pw, pw.chromium.launch(channel="chrome", headless=True) as browser:
        with server(browser, args.image, "monitor") as (cid, ctx, url):
            page, before = watch(cid, ctx, url, args.frames, "before")
            page.close()
            closed = time.monotonic()
            detached = monitor_state(cid, 0, since=before[2])
            if args.frames:
                time.sleep(max(0, closed + 10 - time.monotonic()))
            page, after = watch(cid, ctx, url, args.frames, "after")
            assert before[:2] == detached[:2] == after[:2] and after[2] > before[2]
            check_display(page)
            print(f"Monitor {before[0]}, run {before[1]}: {before[2]}s → {after[2]}s; 320px + Display passed.")
        with server(browser, args.image, "tmux") as (cid, ctx, url):
            page = open_terminal(ctx, url, "Interactive")
            pane = ("exec", cid, "tmux", "capture-pane", "-pt", "gotty:")
            wait_for("tmux prompt", lambda: docker(*pane, check=False))
            page.keyboard.type("printf 'input-%s\\n' received")
            page.keyboard.press("Enter")
            wait_for("keyboard output", lambda: "input-received" in docker(*pane).splitlines())
            print("Authenticated tmux: keyboard output passed.")
