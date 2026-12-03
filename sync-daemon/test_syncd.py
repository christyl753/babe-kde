#!/usr/bin/env python3
"""Tests unitaires pour babe-kde-syncd (messages immédiats/programmés, souvenirs locaux, modes distants & QR Code)."""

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

    def test_user_configurable_remote_modes_and_qr_url_generation(self) -> None:
        # 1. Mode Custom / Tunnel URL configuré par l'utilisateur
        pairing = self.manager.configure_remote_instance(
            {
                "mode": "custom",
                "pairingCode": "AMOUR-9999",
                "customPublicUrl": "https://notre-bureau.trycloudflare.com",
            }
        )
        self.assertEqual(pairing["code"], "AMOUR-9999")
        self.assertEqual(
            pairing["companionUrl"],
            "https://notre-bureau.trycloudflare.com/?pair=AMOUR-9999",
        )

        # 2. Mode Cloud 24h/24 Personnel (Supabase BYO)
        pairing_sb = self.manager.configure_remote_instance(
            {
                "mode": "supabase",
                "pairingCode": "AMOUR-9999",
                "hostedCompanionBaseUrl": "https://christyl753.github.io/babe-kde",
                "supabaseUrl": "https://demo-project.supabase.co",
                "supabaseAnonKey": "eyJDemoAnonKey123",
            }
        )
        self.assertTrue(pairing_sb["supabaseConfigured"])
        self.assertIn("https://christyl753.github.io/babe-kde/?pair=AMOUR-9999", pairing_sb["companionUrl"])
        self.assertIn("mode=supabase", pairing_sb["companionUrl"])
        self.assertIn("sbUrl=https%3A%2F%2Fdemo-project.supabase.co", pairing_sb["companionUrl"])

    def test_http_security_code_required_and_remote_config_local_only(self) -> None:
        import json
        import threading
        import urllib.error
        import urllib.request
        from http.server import ThreadingHTTPServer

        from babe_kde_syncd import create_http_handler

        server = ThreadingHTTPServer(("127.0.0.1", 0), create_http_handler(self.manager))
        port = server.server_address[1]
        threading.Thread(target=server.serve_forever, daemon=True).start()

        def post(path: str, payload: dict, headers: dict | None = None) -> int:
            req = urllib.request.Request(
                f"http://127.0.0.1:{port}{path}",
                data=json.dumps(payload).encode("utf-8"),
                headers={"Content-Type": "application/json", **(headers or {})},
                method="POST",
            )
            try:
                with urllib.request.urlopen(req, timeout=5) as resp:
                    return resp.status
            except urllib.error.HTTPError as exc:
                return exc.code

        def get(path: str, headers: dict | None = None) -> int:
            req = urllib.request.Request(
                f"http://127.0.0.1:{port}{path}",
                headers=headers or {},
                method="GET",
            )
            try:
                with urllib.request.urlopen(req, timeout=5) as resp:
                    return resp.status
            except urllib.error.HTTPError as exc:
                return exc.code

        try:
            # Message sans code couple -> refusé
            self.assertEqual(post("/api/messages", {"body": "Coucou"}), 403)
            # Message avec le bon code -> accepté
            self.assertEqual(post("/api/messages", {"body": "Coucou", "pairingCode": "TOI-MOI-2711"}), 200)
            # Lecture de l'état via un tunnel sans code couple -> refusée
            self.assertEqual(get("/api/state", {"Cf-Connecting-Ip": "203.0.113.7"}), 403)
            # Lecture de l'état via un tunnel avec le bon code -> acceptée
            self.assertEqual(get("/api/state?pair=TOI-MOI-2711", {"Cf-Connecting-Ip": "203.0.113.7"}), 200)
            # Configuration relayée par un tunnel (en-tête de transfert) -> refusée
            self.assertEqual(
                post("/api/remote-config", {"mode": "lan"}, {"Cf-Connecting-Ip": "203.0.113.7"}),
                403,
            )
            # Configuration depuis le PC lui-même (Plasmoid KDE / CLI) -> acceptée
            self.assertEqual(post("/api/remote-config", {"mode": "lan"}), 200)
        finally:
            server.shutdown()
            server.server_close()

    def test_security_rate_limit_strong_code_and_limits(self) -> None:
        import json
        import os
        import stat
        import threading
        import urllib.error
        import urllib.request
        from http.server import ThreadingHTTPServer

        from babe_kde_syncd import AuthRateLimiter, create_http_handler

        # 1. Régénération de code haute entropie (format TOI-MOI-XXXX-XXXX-XXXX)
        pairing = self.manager.configure_remote_instance({"action": "regenerate_code"})
        self.assertRegex(pairing["code"], r"^TOI-MOI-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$")

        # 2. Permissions 0600 sur remote_config.json (POSIX uniquement ; NTFS ne supporte pas chmod 0600)
        if os.name == "posix":
            mode = stat.S_IMODE(os.stat(self.manager.remote_config_file).st_mode)
            self.assertEqual(mode, 0o600)

        # 3. Limite de longueur des messages
        with self.assertRaises(ValueError):
            self.manager.add_morning_message(body="a" * 4001)

        # 4. Rate-limiting anti brute-force (5 échecs -> 429)
        limiter = AuthRateLimiter(max_failures=3, window_sec=60.0, lockout_sec=120.0)
        server = ThreadingHTTPServer(("127.0.0.1", 0), create_http_handler(self.manager, rate_limiter=limiter))
        port = server.server_address[1]
        threading.Thread(target=server.serve_forever, daemon=True).start()

        def get_code(path: str, headers: dict) -> int:
            req = urllib.request.Request(f"http://127.0.0.1:{port}{path}", headers=headers, method="GET")
            try:
                with urllib.request.urlopen(req, timeout=5) as resp:
                    return resp.status
            except urllib.error.HTTPError as exc:
                return exc.code

        try:
            attacker = {"Cf-Connecting-Ip": "198.51.100.99"}
            self.assertEqual(get_code("/api/state?pair=WRONG1", attacker), 403)
            self.assertEqual(get_code("/api/state?pair=WRONG2", attacker), 403)
            self.assertEqual(get_code("/api/state?pair=WRONG3", attacker), 429)
            # Même avec le bon code, l'IP bloquée reste en 429 pendant le lockout
            self.assertEqual(get_code(f"/api/state?pair={pairing['code']}", attacker), 429)
            # Une autre IP légitime avec le bon code passe toujours (200)
            self.assertEqual(
                get_code(f"/api/state?pair={pairing['code']}", {"Cf-Connecting-Ip": "198.51.100.10"}),
                200,
            )
        finally:
            server.shutdown()
            server.server_close()

    def test_supabase_cloud_bridge_sync_and_hybrid_qr(self) -> None:
        import json
        from cloud_sync import SupabaseCloudBridge

        patched = []
        tiny_png = base64.b64decode(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        )

        def fake_http(method: str, url: str, headers: dict, body: bytes | None):
            self.assertEqual(headers.get("apikey"), "sb_secret_test")
            if method == "POST" and "/rest/v1/couples" in url:
                return 201, b""
            if method == "GET" and "/rest/v1/couples" in url:
                return 200, json.dumps([{"id": "couple-uuid-1"}]).encode()
            if method == "GET" and "/rest/v1/morning_messages" in url:
                return 200, json.dumps([
                    {
                        "id": "m-1",
                        "body": "Coucou depuis le cloud 24h/24 !",
                        "sender_note": "Écrit pendant que ton PC était éteint.",
                        "scheduled_time": "08:00",
                        "deliver_immediately": True,
                    }
                ]).encode()
            if method == "GET" and "/rest/v1/album_photos" in url:
                return 200, json.dumps([
                    {
                        "id": "p-1",
                        "storage_path": "couple-uuid-1/photo.png",
                        "caption": "Souvenir cloud",
                        "is_menu_cover": True,
                    }
                ]).encode()
            if method == "GET" and "/storage/v1/object/souvenirs/" in url:
                return 200, tiny_png
            if method == "PATCH":
                patched.append(url)
                return 204, b""
            return 404, b"{}"

        bridge = SupabaseCloudBridge(
            self.manager,
            supabase_url="https://demo.supabase.co",
            secret_key="sb_secret_test",
            http_call=fake_http,
        )
        res = bridge.sync_once()
        self.assertEqual(res["messages"], 1)
        self.assertEqual(res["photos"], 1)
        self.assertEqual(len(patched), 2)
        self.assertEqual(self.manager.state["latestMessage"]["body"], "Coucou depuis le cloud 24h/24 !")
        self.assertTrue(any(p["id"] == "cloud-p-1" for p in self.manager.state["photos"]))

        # QR Code hybride : mode custom (Tailscale) + fallback Supabase
        pairing = self.manager.configure_remote_instance(
            {
                "mode": "custom",
                "customPublicUrl": "https://pc-demo.tail1234.ts.net",
                "supabaseUrl": "https://demo.supabase.co",
                "supabaseAnonKey": "sb_publishable_demo123",
            }
        )
        self.assertIn("https://pc-demo.tail1234.ts.net/?pair=", pairing["companionUrl"])
        self.assertIn("sbUrl=https%3A%2F%2Fdemo.supabase.co", pairing["companionUrl"])
        self.assertIn("sbKey=sb_publishable_demo123", pairing["companionUrl"])


if __name__ == "__main__":
    unittest.main()
