import importlib.util
from pathlib import Path
import tempfile
import unittest

specification = importlib.util.spec_from_file_location("zalo_guard_installer", Path(__file__).with_name("install.py"))
installer = importlib.util.module_from_spec(specification)
specification.loader.exec_module(installer)


def sources(gap="35e3"):
    return {
        "send": """import { randomUUID } from "node:crypto";
// extensions/zalouser/src/send.ts
const ZALO_TEXT_LIMIT = 2e3;
async function sendMessageZalouser(threadId, text, options = {}) {
	const { onDeliveryResult, ...transportOptions } = options;
	const prepared = { text };
	const chunkText = prepared.text;
	return existingMediaSender(prepared, transportOptions);
}
""",
        "monitor": """function monitorMessage() {
			const normalizedTo = isGroup ? `zalouser:group:${chatId}` : `zalouser:${chatId}`;
			let bodyForAgent = rawBody;
			const ctxPayload = { message: { bodyForAgent, rawBody } };
			return ctxPayload;
}
""",
        "low": f"""import {{ randomUUID }} from "node:crypto";
const LISTENER_WATCHDOG_MAX_GAP_MS = {gap};
""",
    }


class InstallerTests(unittest.TestCase):
    def test_scope_and_latest_layout(self):
        original = sources()
        patched = installer.patch_sources(original, "/home/synthetic/.openclaw/tools/zalo-text-delivery-guard/guard.mjs")
        self.assertEqual(original, sources())
        self.assertIn("sendGuardedText", patched["send"])
        self.assertIn("markdownToIR(input)", patched["send"])
        self.assertIn("textDeliveryContext", patched["monitor"])
        self.assertIn("180e3", patched["low"])

    def test_reapplication_is_identical(self):
        path = "/root/.openclaw/tools/zalo-text-delivery-guard/guard.mjs"
        patched = installer.patch_sources(sources(), path)
        self.assertEqual(installer.patch_sources(patched, path), patched)

    def test_partial_or_old_layout_is_rejected(self):
        path = "/root/.openclaw/tools/zalo-text-delivery-guard/guard.mjs"
        patched = installer.patch_sources(sources(), path)
        patched["monitor"] = sources()["monitor"]
        with self.assertRaises(ValueError): installer.patch_sources(patched, path)
        old = sources(); old["send"] = old["send"].replace("const chunkText = prepared.text;", "const oldLayout = true;")
        with self.assertRaises(ValueError): installer.patch_sources(old, path)

    def test_existing_reviewed_watchdog_is_preserved(self):
        patched = installer.patch_sources(sources("180e3"), "/root/.openclaw/tools/zalo-text-delivery-guard/guard.mjs")
        self.assertEqual(patched["low"].count("const LISTENER_WATCHDOG_MAX_GAP_MS = 180e3;"), 1)

    def test_health_and_private_atomic_write(self):
        healthy = installer.channel_health("- Zalo Personal default: configured, linked, running, connected, works\n- Telegram test: running, works")
        self.assertTrue(healthy["zalo"] and healthy["telegram"])
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "snapshot.json"
            installer.atomic_write(path, b"synthetic-data", 0o600)
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__": unittest.main()
