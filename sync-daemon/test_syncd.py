#!/usr/bin/env python3
"""Tests unitaires et simulation d'API pour babe-kde-syncd (messages du matin, photos, Google Photos)."""

import base64
import tempfile
import unittest
from pathlib import Path

from babe_kde_syncd import BabeKdeStateManager
from google_photos_sync import extract_photos_from_shared_album_html


class TestBabeKdeSyncDaemon(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.base_path = Path(self.tmp_dir.name)
        self.data_dir = self.base_path / "data"
        self.souvenirs_dir = self.base_path / "souvenirs"
        self.manager = BabeKdeStateManager(
            data_dir=self.data_dir,
            souvenirs_dir=self.souvenirs_dir,
            companion_url="https://toietmoi.app",
            pairing_code="TOI-MOI-7777",
        )

    def tearDown(self) -> None:
        self.tmp_dir.cleanup()

    def test_initial_state_and_immediate_morning_message(self) -> None:
        self.assertTrue(self.manager.state_file.exists())
        self.assertEqual(self.manager.state["pairing"]["code"], "TOI-MOI-7777")

        msg = self.manager.add_morning_message(
            body="Bonjour mon cœur, passe une merveilleuse journée sur Nobara KDE !",
            sender_note="Ton amour, dès le réveil.",
            scheduled_time="07:30",
            deliver_immediately=True,
        )
        self.assertTrue(msg["isDelivered"])
        self.assertEqual(self.manager.state["latestMessage"]["body"], msg["body"])
        self.assertGreaterEqual(len(self.manager.state["messages"]), 2)

    def test_scheduled_morning_message_delivery_at_0730(self) -> None:
        msg = self.manager.add_morning_message(
            body="Petit mot programmé la veille pour ton réveil à 07:30 ♡",
            scheduled_time="07:30",
            deliver_immediately=False,
        )
        self.assertFalse(msg["isDelivered"])
        self.assertEqual(len(self.manager.state["pendingScheduledMessages"]), 1)

        # À 06:45, le message ne doit pas encore être délivré
        early = self.manager.check_due_scheduled_messages(current_hhmm="06:45")
        self.assertEqual(len(early), 0)

        # À 07:30, le message est publié sur le bureau KDE
        due = self.manager.check_due_scheduled_messages(current_hhmm="07:30")
        self.assertEqual(len(due), 1)
        self.assertEqual(self.manager.state["latestMessage"]["body"], msg["body"])
        self.assertEqual(len(self.manager.state["pendingScheduledMessages"]), 0)

    def test_add_photo_from_companion_and_local_folder(self) -> None:
        # 1x1 pixel PNG base64
        tiny_png = (
            "data:image/png;base64,"
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        )
        photo = self.manager.add_photo_from_companion(
            caption="Week-end à deux",
            image_data_url=tiny_png,
            set_as_favorite=True,
        )
        self.assertTrue(Path(photo["localPath"]).exists())
        self.assertEqual(self.manager.state["favoritePhoto"]["caption"], "Week-end à deux")

        # Ajout d'un fichier dans ~/Images/Nos souvenirs
        sample_local = self.souvenirs_dir / "Vacances_Ete.png"
        sample_local.write_bytes(base64.b64decode(tiny_png.split(",", 1)[1]))
        added_count = self.manager.scan_local_souvenirs_folder()
        self.assertEqual(added_count, 1)

    def test_google_photos_html_extractor(self) -> None:
        fake_html = """
        <html>
          <head><meta property="og:title" content="Toi &amp; Moi · Souvenirs 2026"/></head>
          <body>
            <script>
              var data = ["https://lh3.googleusercontent.com/pw/AP1GczTestPhotoOne123456789",
                          "https://lh3.googleusercontent.com/pw/AP1GczTestPhotoTwo987654321"];
            </script>
          </body>
        </html>
        """
        extracted = extract_photos_from_shared_album_html(fake_html)
        self.assertEqual(extracted["albumTitle"], "Toi & Moi · Souvenirs 2026")
        self.assertEqual(len(extracted["photoUrls"]), 2)
        self.assertTrue(extracted["photoUrls"][0].endswith("=w1600-h1600"))


if __name__ == "__main__":
    unittest.main()
