#!/usr/bin/env python3
"""Голосовой форсаж — native Linux music runner."""

from __future__ import annotations

import json
import math
import random
import shutil
import subprocess
import sys
import time
import tkinter as tk
import uuid
from pathlib import Path
from tkinter import filedialog, messagebox, simpledialog

try:
    import pygame
except ImportError:
    print("Не найден Pygame. Установите зависимости: python3 -m pip install -r requirements.txt")
    raise SystemExit(1)


APP_NAME = "Голосовой форсаж"
DATA_DIR = Path.home() / ".local" / "share" / "golosovoy-forsazh"
MUSIC_DIR = DATA_DIR / "music"
LYRICS_DIR = DATA_DIR / "lyrics"
LIBRARY_FILE = DATA_DIR / "library.json"
WIDTH, HEIGHT = 1120, 760
FPS = 60
BG = (12, 13, 19)
PANEL = (20, 21, 30)
PANEL_2 = (25, 26, 37)
LINE = (47, 48, 61)
WHITE = (244, 243, 239)
MUTED = (139, 140, 153)
LIME = (203, 255, 97)
PURPLE = (158, 128, 255)
PINK = (255, 124, 186)


def ensure_dirs() -> None:
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    LYRICS_DIR.mkdir(parents=True, exist_ok=True)


def load_library() -> list[dict]:
    ensure_dirs()
    try:
        tracks = json.loads(LIBRARY_FILE.read_text(encoding="utf-8"))
        return [track for track in tracks if Path(track.get("audio", "")).is_file()]
    except (OSError, json.JSONDecodeError, TypeError):
        return []


def save_library(tracks: list[dict]) -> None:
    ensure_dirs()
    LIBRARY_FILE.write_text(json.dumps(tracks, ensure_ascii=False, indent=2), encoding="utf-8")


def get_duration(path: Path) -> float:
    """Read duration with ffprobe if installed, then fall back to WAV headers."""
    try:
        result = subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", str(path)],
            capture_output=True, text=True, timeout=3, check=False,
        )
        if result.returncode == 0:
            return max(1.0, float(result.stdout.strip()))
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    try:
        import wave
        with wave.open(str(path), "rb") as audio:
            return audio.getnframes() / audio.getframerate()
    except (OSError, wave.Error, ZeroDivisionError):
        return 180.0


def add_track(root: tk.Tk, tracks: list[dict]) -> bool:
    source = filedialog.askopenfilename(
        parent=root, title="Выберите песню",
        filetypes=[("Аудио", "*.mp3 *.ogg *.wav *.flac *.opus *.m4a"), ("Все файлы", "*.*")],
    )
    if not source:
        return False
    source_path = Path(source)
    title = simpledialog.askstring("Новая песня", "Название песни:", initialvalue=source_path.stem, parent=root)
    if title is None:
        return False
    lyric_path = filedialog.askopenfilename(
        parent=root, title="Выберите текст песни (можно отменить)",
        filetypes=[("Текст песни", "*.lrc *.txt"), ("Все файлы", "*.*")],
    )
    track_id = uuid.uuid4().hex
    target_audio = MUSIC_DIR / f"{track_id}{source_path.suffix.lower()}"
    shutil.copy2(source_path, target_audio)
    target_lyrics = ""
    if lyric_path:
        lyric_source = Path(lyric_path)
        target = LYRICS_DIR / f"{track_id}{lyric_source.suffix.lower()}"
        shutil.copy2(lyric_source, target)
        target_lyrics = str(target)
    tracks.append({"id": track_id, "title": title.strip() or source_path.stem, "audio": str(target_audio), "lyrics": target_lyrics, "duration": get_duration(target_audio)})
    save_library(tracks)
    return True


def read_lyrics(track: dict) -> list[tuple[float, str]]:
    path = Path(track.get("lyrics", ""))
    if not path.is_file():
        return []
    try:
        text = path.read_text(encoding="utf-8-sig")
    except (OSError, UnicodeDecodeError):
        return []
    timed: list[tuple[float, str]] = []
    plain: list[str] = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("[") and "]" in line:
            stamp, _, words = line.partition("]")
            try:
                mins, seconds = stamp[1:].split(":", 1)
                timed.append((int(mins) * 60 + float(seconds), words.strip() or "♪"))
            except ValueError:
                plain.append(line)
        else:
            plain.append(line)
    if timed:
        return sorted(timed)
    duration = float(track.get("duration", 180))
    step = max(2.5, duration / max(1, len(plain)))
    return [(index * step, line) for index, line in enumerate(plain)]


class MusicRunner:
    def __init__(self) -> None:
        pygame.init()
        try:
            pygame.mixer.init()
        except pygame.error as exc:
            print(f"Аудио недоступно: {exc}")
        self.screen = pygame.display.set_mode((WIDTH, HEIGHT), pygame.RESIZABLE)
        pygame.display.set_caption(f"♫  {APP_NAME}")
        self.clock = pygame.time.Clock()
        self.fonts = {
            "tiny": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 12),
            "small": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 14),
            "body": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 17),
            "medium": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 21, bold=True),
            "title": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 39, bold=True),
            "hero": pygame.font.SysFont(["Noto Sans", "DejaVu Sans"], 47, bold=True),
        }
        self.root = tk.Tk()
        self.root.withdraw()
        self.tracks = load_library()
        self.selected = 0 if self.tracks else -1
        self.screen_mode = "home"
        self.difficulty = 1
        self.difficulty_names = ["ЛЕГКО", "НОРМАЛЬНО", "ГОРЯЧО"]
        self.elapsed = 0.0
        self.duration = 0.0
        self.score = 0
        self.player_lane = 1
        self.target_lane = 1
        self.player_y = 0.5
        self.target_y = 0.5
        self.obstacles: list[dict] = []
        self.terrain: list[tuple[float, float, float]] = []
        self.lyrics: list[tuple[float, str]] = []
        self.paused = False
        self.countdown_until = 0.0
        self.message = ""
        self.message_until = 0.0
        self.scroll = 0
        self.last_update = time.monotonic()

    def text(self, value: str, x: int, y: int, color=WHITE, font="small", anchor="topleft") -> pygame.Rect:
        image = self.fonts[font].render(str(value), True, color)
        rect = image.get_rect(**{anchor: (x, y)})
        self.screen.blit(image, rect)
        return rect

    def button(self, rect: pygame.Rect, label: str, accent=False, small=False) -> None:
        mouse = pygame.mouse.get_pos()
        active = rect.collidepoint(mouse)
        color = LIME if accent else (PANEL_2 if active else (31, 32, 43))
        pygame.draw.rect(self.screen, color, rect, border_radius=8)
        pygame.draw.rect(self.screen, (112, 142, 66) if accent else LINE, rect, 1, border_radius=8)
        self.text(label, rect.centerx, rect.centery, BG if accent else WHITE, "tiny" if small else "small", "center")

    def rounded_panel(self, rect: pygame.Rect, color=PANEL) -> None:
        pygame.draw.rect(self.screen, color, rect, border_radius=12)
        pygame.draw.rect(self.screen, LINE, rect, 1, border_radius=12)

    def start_game(self) -> None:
        if not (0 <= self.selected < len(self.tracks)):
            return
        self.elapsed = 0.0
        self.score = 0
        self.player_lane = self.target_lane = 1
        self.player_y = self.target_y = 0.5
        self.duration = float(self.tracks[self.selected].get("duration", 180))
        self.lyrics = read_lyrics(self.tracks[self.selected])
        self.generate_level()
        self.screen_mode = "countdown"
        self.countdown_until = time.monotonic() + 2.7
        self.paused = False
        try:
            pygame.mixer.music.stop()
            pygame.mixer.music.load(self.tracks[self.selected]["audio"])
        except pygame.error as exc:
            self.message = f"Не удалось открыть аудио: {exc}"
            self.message_until = time.monotonic() + 5
            self.screen_mode = "home"

    def generate_level(self) -> None:
        self.obstacles = []
        rng = random.Random(self.tracks[self.selected]["id"] + str(self.difficulty))
        spacing = [3.8, 3.0, 2.35][self.difficulty]
        depth_range = [(0.22, 0.34), (0.27, 0.42), (0.31, 0.47)][self.difficulty]
        moment = 2.2
        while moment < self.duration - 1.7:
            width = rng.uniform(1.1, 2.25)
            self.obstacles.append({
                "time": moment,
                "width": width,
                "side": rng.choice(("top", "bottom")),
                "depth": rng.uniform(*depth_range),
            })
            moment += spacing * rng.uniform(.78, 1.24)

        # Store the two edges of the safe corridor. Each obstacle grows out of
        # one wall, with short ramps and a flat top, like the reference track.
        self.terrain = []
        step = 0.18
        for index in range(math.ceil(self.duration / step) + 1):
            timestamp = index * step
            top_depth = 0.0
            bottom_depth = 0.0
            for obstacle in self.obstacles:
                ramp = 0.42
                local = timestamp - obstacle["time"]
                if local < -ramp or local > obstacle["width"] + ramp:
                    continue
                if local < 0:
                    envelope = (local + ramp) / ramp
                elif local > obstacle["width"]:
                    envelope = 1 - (local - obstacle["width"]) / ramp
                else:
                    envelope = 1.0
                envelope = max(0.0, min(1.0, envelope))
                depth = obstacle["depth"] * envelope
                if obstacle["side"] == "top":
                    top_depth = max(top_depth, depth)
                else:
                    bottom_depth = max(bottom_depth, depth)
            self.terrain.append((timestamp, 0.045 + top_depth, 0.955 - bottom_depth))

    def update(self, dt: float) -> None:
        now = time.monotonic()
        if self.screen_mode == "countdown" and now >= self.countdown_until:
            try:
                pygame.mixer.music.play()
            except pygame.error:
                pass
            self.screen_mode = "game"
            self.last_update = now
        if self.screen_mode != "game" or self.paused:
            return
        self.elapsed += dt
        self.player_y += (self.target_y - self.player_y) * min(1, dt * 8)
        top, bottom = self.corridor_at(self.elapsed)
        if self.player_y - .025 < top or self.player_y + .025 > bottom:
            self.screen_mode = "crash"
            pygame.mixer.music.stop()
            return
        self.score = sum(1 for obstacle in self.obstacles if obstacle["time"] + obstacle["width"] < self.elapsed)
        if self.elapsed >= self.duration:
            self.screen_mode = "win"
            pygame.mixer.music.stop()

    def corridor_at(self, timestamp: float) -> tuple[float, float]:
        if not self.terrain:
            return .045, .955
        index = min(len(self.terrain) - 2, max(0, int(timestamp / .18)))
        first, second = self.terrain[index], self.terrain[index + 1]
        ratio = max(0.0, min(1.0, (timestamp - first[0]) / max(.001, second[0] - first[0])))
        return first[1] + (second[1] - first[1]) * ratio, first[2] + (second[2] - first[2]) * ratio

    def draw_header(self, w: int) -> None:
        pygame.draw.line(self.screen, (34, 35, 46), (0, 67), (w, 67), 1)
        pygame.draw.rect(self.screen, LIME, (28, 19, 30, 30), border_radius=8)
        self.text("♫", 43, 34, BG, "medium", "center")
        self.text("ГОЛОСОВОЙ", 70, 22, WHITE, "small")
        self.text("ФОРСАЖ", 166, 22, LIME, "small")
        self.text("●  ТОЛЬКО ДЛЯ СВОИХ", w - 28, 28, MUTED, "tiny", "topright")

    def draw_home(self) -> None:
        w, h = self.screen.get_size()
        self.screen.fill(BG)
        self.draw_header(w)
        self.text("♫  КАРАОКЕ НА МАКСИМАЛКАХ", 31, 91, LIME, "tiny")
        self.text("Пой громче.", 28, 119, WHITE, "hero")
        self.text("Увернись ловчее.", 28, 170, LIME, "hero")
        self.text("Проведи шар сквозь музыкальный хаос и не потеряй ритм.", 32, 231, MUTED, "small")

        side_w = min(350, max(280, int(w * .32)))
        side = pygame.Rect(25, 278, side_w, h - 311)
        self.rounded_panel(side)
        self.text("ТВОЯ КОЛЛЕКЦИЯ", side.x + 18, side.y + 18, MUTED, "tiny")
        self.text("Выбери трек", side.x + 18, side.y + 42, WHITE, "medium")
        pygame.draw.line(self.screen, LINE, (side.x + 16, side.y + 77), (side.right - 16, side.y + 77))
        list_top = side.y + 89
        visible = max(1, (side.height - 160) // 62)
        if self.selected >= visible + self.scroll:
            self.scroll = self.selected - visible + 1
        self.scroll = max(0, min(self.scroll, max(0, len(self.tracks) - visible)))
        for index in range(self.scroll, min(len(self.tracks), self.scroll + visible)):
            track = self.tracks[index]
            row = pygame.Rect(side.x + 12, list_top + (index - self.scroll) * 60, side.width - 24, 52)
            selected = index == self.selected
            pygame.draw.rect(self.screen, (34, 38, 28) if selected else PANEL_2, row, border_radius=8)
            if selected:
                pygame.draw.rect(self.screen, (103, 132, 63), row, 1, border_radius=8)
            pygame.draw.rect(self.screen, [LIME, PURPLE, PINK][index % 3], (row.x + 9, row.y + 9, 34, 34), border_radius=7)
            self.text("♫", row.x + 26, row.y + 26, BG, "small", "center")
            title = track.get("title", "Без названия")
            if len(title) > 24:
                title = title[:23] + "…"
            self.text(title, row.x + 52, row.y + 9, WHITE, "small")
            self.text(f"{self.duration_label(track.get('duration', 0))}  ·  {'ТЕКСТ ЕСТЬ' if track.get('lyrics') else 'БЕЗ ТЕКСТА'}", row.x + 52, row.y + 30, MUTED, "tiny")
            if selected:
                self.text("●", row.right - 15, row.centery, LIME, "tiny", "center")

        add_y = side.bottom - 91
        self.button(pygame.Rect(side.x + 14, add_y, side.width - 28, 39), "+  Добавить свою песню", accent=True)
        self.text("Поддерживаются MP3, OGG, WAV и тексты .TXT / .LRC", side.x + 17, add_y + 49, MUTED, "tiny")

        game_x = side.right + 17
        game_w = w - game_x - 25
        game = pygame.Rect(game_x, 278, game_w, h - 311)
        self.rounded_panel(game)
        self.text("ТРАССА ГОТОВА", game.x + 17, game.y + 15, MUTED, "tiny")
        self.text(self.difficulty_names[self.difficulty], game.right - 17, game.y + 15, MUTED, "tiny", "topright")
        field = pygame.Rect(game.x + 1, game.y + 39, game.width - 2, game.height - 111)
        self.draw_track(field, preview=True)
        selected_track = self.tracks[self.selected] if 0 <= self.selected < len(self.tracks) else None
        if selected_track:
            self.text("ТВОЯ ТРАССА ЖДЁТ", game.centerx, field.centery - 31, MUTED, "tiny", "center")
            title = selected_track.get("title", "Песня")
            self.text(title[:32], game.centerx, field.centery - 6, WHITE, "medium", "center")
            self.text("↑ ↓ или W / S — движение     SPACE — пауза", game.centerx, field.centery + 24, MUTED, "tiny", "center")
        else:
            self.text("Добавь песню, чтобы начать заезд", game.centerx, field.centery, MUTED, "small", "center")
        pygame.draw.line(self.screen, LINE, (game.x + 15, game.bottom - 59), (game.right - 15, game.bottom - 59))
        self.text("СЛОЖНОСТЬ", game.x + 18, game.bottom - 41, MUTED, "tiny")
        diff_rect = pygame.Rect(game.x + 100, game.bottom - 48, 124, 32)
        self.button(diff_rect, f"{self.difficulty_names[self.difficulty]}  ▾", small=True)
        self.button(pygame.Rect(game.right - 138, game.bottom - 49, 119, 34), "▶  СТАРТ", accent=True)
        if self.message and time.monotonic() < self.message_until:
            self.text(self.message[:90], w // 2, h - 12, PINK, "tiny", "bottom")
        self.home_rects = {"add": pygame.Rect(side.x + 14, add_y, side.width - 28, 39), "start": pygame.Rect(game.right - 138, game.bottom - 49, 119, 34), "difficulty": diff_rect, "rows": [(index, pygame.Rect(side.x + 12, list_top + (index - self.scroll) * 60, side.width - 24, 52)) for index in range(self.scroll, min(len(self.tracks), self.scroll + visible))]}

    @staticmethod
    def duration_label(value: float) -> str:
        minutes, seconds = divmod(max(0, int(value)), 60)
        return f"{minutes:02d}:{seconds:02d}"

    def draw_track(self, rect: pygame.Rect, preview=False) -> None:
        # Side-on scrolling corridor: gray safe space, charcoal walls and the
        # characteristic bright yellow edge from the supplied reference.
        pygame.draw.rect(self.screen, (30, 30, 29), rect)
        span = 9.5
        player_x = rect.left + rect.width * .5
        sample_count = max(80, rect.width // 5)
        samples: list[tuple[int, float, float]] = []
        for index in range(sample_count + 1):
            x = rect.left + int(rect.width * index / sample_count)
            timestamp = self.elapsed + ((x - player_x) / max(1, rect.width)) * span if not preview else index / sample_count * 16
            if preview:
                # A deterministic jagged silhouette for the menu preview.
                phase = timestamp
                top = .12 + max(0, math.sin(phase * .83 + .5)) ** 12 * .24
                bottom = .88 - max(0, math.sin(phase * .69 + 2.0)) ** 10 * .27
                top += max(0, math.sin(phase * 1.72)) ** 24 * .12
                bottom -= max(0, math.sin(phase * 1.21 + 1.3)) ** 20 * .10
            else:
                top, bottom = self.corridor_at(timestamp)
            samples.append((x, rect.top + top * rect.height, rect.top + bottom * rect.height))

        top_wall = [(rect.left, rect.top), (rect.right, rect.top)] + [(x, int(top)) for x, top, _ in reversed(samples)]
        bottom_wall = [(rect.left, rect.bottom), (rect.right, rect.bottom)] + [(x, int(bottom)) for x, _, bottom in samples]
        pygame.draw.polygon(self.screen, (34, 34, 33), top_wall)
        pygame.draw.polygon(self.screen, (34, 34, 33), bottom_wall)
        pygame.draw.polygon(self.screen, (184, 184, 181), [(x, int(top)) for x, top, _ in samples] + [(x, int(bottom)) for x, _, bottom in reversed(samples)])

        # Soft horizontal streaks are intentionally subtle, like textured dark road.
        texture = (49, 49, 47)
        for y in range(rect.top + 4, rect.bottom, 9):
            start = None
            for x, top, bottom in samples:
                in_wall = y < top - 3 or y > bottom + 3
                if in_wall and start is None:
                    start = x
                elif not in_wall and start is not None:
                    pygame.draw.line(self.screen, texture, (start, y), (x, y), 1)
                    start = None
            if start is not None:
                pygame.draw.line(self.screen, texture, (start, y), (rect.right, y), 1)

        top_edge = [(x, int(top)) for x, top, _ in samples]
        bottom_edge = [(x, int(bottom)) for x, _, bottom in samples]
        if len(top_edge) > 1:
            pygame.draw.lines(self.screen, (15, 15, 14), False, [(x, y + 3) for x, y in top_edge], 12)
            pygame.draw.lines(self.screen, (15, 15, 14), False, [(x, y - 3) for x, y in bottom_edge], 12)
            pygame.draw.lines(self.screen, (239, 196, 32), False, top_edge, 7)
            pygame.draw.lines(self.screen, (239, 196, 32), False, bottom_edge, 7)
            pygame.draw.lines(self.screen, (255, 220, 58), False, top_edge, 2)
            pygame.draw.lines(self.screen, (255, 220, 58), False, bottom_edge, 2)

        if not preview:
            # The avatar remains near the center while obstacles scroll in from the right.
            ball_y = rect.top + self.player_y * rect.height
            radius = max(13, min(22, int(rect.height * .035)))
            pygame.draw.ellipse(self.screen, (102, 48, 49), (int(player_x - radius * 1.5), int(ball_y + radius * .8), radius * 3, radius))
            pygame.draw.circle(self.screen, (116, 29, 36), (int(player_x), int(ball_y)), radius + 2)
            pygame.draw.circle(self.screen, (222, 55, 62), (int(player_x), int(ball_y)), radius)
            pygame.draw.circle(self.screen, (255, 126, 125), (int(player_x - radius * .29), int(ball_y - radius * .32)), max(3, radius // 3))
            pygame.draw.circle(self.screen, (255, 156, 146), (int(player_x - radius * .43), int(ball_y - radius * .48)), max(2, radius // 6))

    def draw_game(self) -> None:
        w, h = self.screen.get_size()
        self.screen.fill(BG)
        self.draw_header(w)
        track = self.tracks[self.selected]
        self.text(track.get("title", "Песня"), 30, 89, WHITE, "medium")
        self.text(f"{self.difficulty_names[self.difficulty]}   ·   {self.duration_label(self.elapsed)} / {self.duration_label(self.duration)}   ·   ПРОЙДЕНО {self.score}", w - 28, 96, MUTED, "tiny", "topright")
        field = pygame.Rect(24, 123, w - 48, h - 274)
        self.rounded_panel(field, (15, 16, 24))
        self.draw_track(field, preview=False)
        progress = min(1, self.elapsed / max(1, self.duration))
        pygame.draw.rect(self.screen, (49, 50, 61), (28, h - 131, w - 56, 4), border_radius=2)
        pygame.draw.rect(self.screen, LIME, (28, h - 131, int((w - 56) * progress), 4), border_radius=2)
        lyric = self.current_lyric()
        pygame.draw.rect(self.screen, PANEL, (24, h - 116, w - 48, 63), border_radius=10)
        self.text("ТЕКСТ ПЕСНИ", 41, h - 104, MUTED, "tiny")
        self.text(lyric[:90] if lyric else "Добавь текст .txt или .lrc к песне", w // 2, h - 84, LIME if lyric else MUTED, "medium" if lyric else "small", "center")
        self.button(pygame.Rect(25, h - 43, 112, 31), "ESC  ВЫЙТИ", small=True)
        self.button(pygame.Rect(w - 142, h - 43, 117, 31), "SPACE  ПАУЗА", small=True)
        if self.screen_mode == "countdown":
            count = max(1, math.ceil((self.countdown_until - time.monotonic()) / .9))
            self.draw_center_card(str(count), "ПРИГОТОВЬСЯ ПЕТЬ", "Собирай ноты и обходи препятствия")
        if self.paused:
            self.draw_center_card("Ⅱ", "ПАУЗА", "Нажми пробел, чтобы продолжить")

    def current_lyric(self) -> str:
        current = ""
        for timestamp, line in self.lyrics:
            if timestamp <= self.elapsed:
                current = line
            else:
                break
        return current

    def draw_center_card(self, title: str, kicker: str, subtitle: str) -> None:
        w, h = self.screen.get_size()
        shade = pygame.Surface((w, h), pygame.SRCALPHA)
        shade.fill((7, 8, 14, 190))
        self.screen.blit(shade, (0, 0))
        self.text(kicker, w // 2, h // 2 - 59, LIME, "tiny", "center")
        self.text(title, w // 2, h // 2 - 7, WHITE, "hero", "center")
        self.text(subtitle, w // 2, h // 2 + 43, MUTED, "small", "center")

    def draw_result(self) -> None:
        w, h = self.screen.get_size()
        self.screen.fill(BG)
        self.draw_header(w)
        won = self.screen_mode == "win"
        self.text("✦" if won else "×", w // 2, h // 2 - 96, LIME if won else PINK, "hero", "center")
        self.text("КРАСИВО!" if won else "ПРЕПЯТСТВИЕ!", w // 2, h // 2 - 35, WHITE, "title", "center")
        self.text(f"Собрано нот: {self.score}", w // 2, h // 2 + 19, MUTED, "body", "center")
        self.button(pygame.Rect(w // 2 - 150, h // 2 + 77, 140, 43), "↻  ЕЩЁ РАЗ", accent=True)
        self.button(pygame.Rect(w // 2 + 10, h // 2 + 77, 140, 43), "В КОЛЛЕКЦИЮ")
        self.result_rects = {"retry": pygame.Rect(w // 2 - 150, h // 2 + 77, 140, 43), "home": pygame.Rect(w // 2 + 10, h // 2 + 77, 140, 43)}

    def on_key(self, key: int) -> None:
        if key == pygame.K_ESCAPE:
            if self.screen_mode in ("game", "countdown"):
                pygame.mixer.music.stop()
                self.screen_mode = "home"
            else:
                pygame.event.post(pygame.event.Event(pygame.QUIT))
        elif key in (pygame.K_UP, pygame.K_w):
            self.target_y = max(.07, self.target_y - .09)
        elif key in (pygame.K_DOWN, pygame.K_s):
            self.target_y = min(.93, self.target_y + .09)
        elif key == pygame.K_SPACE and self.screen_mode == "game":
            self.paused = not self.paused
            try:
                pygame.mixer.music.pause() if self.paused else pygame.mixer.music.unpause()
            except pygame.error:
                pass

    def on_click(self, pos: tuple[int, int]) -> None:
        if self.screen_mode == "home":
            if self.home_rects["add"].collidepoint(pos):
                if add_track(self.root, self.tracks):
                    self.selected = len(self.tracks) - 1
            elif self.home_rects["start"].collidepoint(pos):
                self.start_game()
            elif self.home_rects["difficulty"].collidepoint(pos):
                self.difficulty = (self.difficulty + 1) % len(self.difficulty_names)
            else:
                for index, rect in self.home_rects["rows"]:
                    if rect.collidepoint(pos):
                        self.selected = index
                        break
        elif self.screen_mode in ("win", "crash"):
            if self.result_rects["retry"].collidepoint(pos):
                self.start_game()
            elif self.result_rects["home"].collidepoint(pos):
                self.screen_mode = "home"

    def run(self) -> None:
        alive = True
        while alive:
            dt = min(.05, self.clock.tick(FPS) / 1000)
            self.update(dt)
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    alive = False
                elif event.type == pygame.VIDEORESIZE:
                    self.screen = pygame.display.set_mode(event.size, pygame.RESIZABLE)
                elif event.type == pygame.KEYDOWN:
                    self.on_key(event.key)
                elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                    self.on_click(event.pos)
                elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 4 and self.screen_mode == "home":
                    self.scroll = max(0, self.scroll - 1)
                elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 5 and self.screen_mode == "home":
                    self.scroll += 1
                elif event.type == pygame.MOUSEWHEEL and self.screen_mode == "home":
                    self.scroll = max(0, self.scroll - event.y)
            if self.screen_mode == "home":
                self.draw_home()
            elif self.screen_mode in ("game", "countdown"):
                self.draw_game()
            else:
                self.draw_result()
            pygame.display.flip()
        try:
            pygame.mixer.music.stop()
            pygame.quit()
        except pygame.error:
            pass
        self.root.destroy()


def main() -> None:
    try:
        MusicRunner().run()
    except KeyboardInterrupt:
        pygame.quit()
        sys.exit(0)


if __name__ == "__main__":
    main()
