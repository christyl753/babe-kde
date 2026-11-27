#!/usr/bin/env python3
"""Tests unitaires pour babe-kde-syncd (messages immédiats/programmés, souvenirs locaux, vérification code couple)."""

import base64
import tempfile
import unittest
from pathlib import Path

from babe_kde_syncd import BabeKdeStateManager


TINY_PNG = (
    "data:image/png;base64,"
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
)


class TestBabeKdeSyncDaemon(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        base = Path(self.tmp_dir.name)
        self.manager = BabeKdeStateManager(
            data_dir=base / "data",
            souvenirs_dir=base / "souvenirs",
            www_dir=base / "www",
            companion_url="http://192.168.1.42:8765",
            pairing_code="TOI-MOI-2711",
        )

    def tearDown(self) -> None:
        self.tmp_dir.cleanup()

    def test_initial_state_and_immediate_message(self) -> None:
        self.assertTrue(self.manager.state_file.exists())
        self.assertEqual(
            self.manager.state["pairing"]["companionUrl"],
            "http://192.168.1.42:8765/?pair=TOI-MOI-2711",
        )

        msg = self.manager.add_morning_message(
            body="Coucou mon amour, belle journée à toi !",
            sender_note="Un message d'elle, rien que pour toi.",
            deliver_immediately=True,
        )
        self.assertTrue(msg["isDelivered"])
        self.assertEqual(self.manager.state["latestMessage"]["body"], msg["body"])
        self.assertTrue(self.manager.verify_code("toi-moi-2711"))
        self.assertFalse(self.manager.verify_code("MAUVAIS-CODE"))

    def test_scheduled_morning_message_delivery(self) -> None:
        msg = self.manager.add_morning_message(
            body="Petit mot programmé pour 07:30",
            scheduled_time="07:30",
            deliver_immediately=False,
        )
        self.assertFalse(msg["isDelivered"])
        target_date = msg["deliverOnDate"]

        early = self.manager.check_due_scheduled_messages(current_hhmm="06:45", current_date_iso=target_date)
        self.assertEqual(len(early), 0)

        due = self.manager.check_due_scheduled_messages(current_hhmm="07:30", current_date_iso=target_date)
        self.assertEqual(len(due), 1)
        self.assertEqual(self.manager.state["latestMessage"]["body"], msg["body"])
        self.assertEqual(len(self.manager.state["pendingScheduledMessages"]), 0)

    def test_photo_saved_in_souvenirs_and_scanned(self) -> None:
        photo = self.manager.add_photo_from_companion(
            caption="Notre week-end",
            image_data_url=TINY_PNG,
            set_as_favorite=True,
        )
        saved_file = Path(photo["localPath"])
        self.assertTrue(saved_file.exists())
        self.assertEqual(saved_file.parent, self.manager.souvenirs_dir)
        self.assertEqual(self.manager.state["favoritePhoto"]["caption"], "Notre week-end")

        extra = self.manager.souvenirs_dir / "Balade_Soir.png"
        extra.write_bytes(base64.b64decode(TINY_PNG.split(",", 1)[1]))
        added = self.manager.scan_local_souvenirs_folder()
        self.assertEqual(added, 1)


if __name__ == "__main__":
    unittest.main()
