import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


RELEASE = Path(__file__).resolve().parents[1]


def load_script(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), RELEASE / 'zalo' / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


recovery = load_script('check-zalo-recovery')
zalo_config = load_script('configure-zalo')


def status(**changes):
    account = {'accountId': 'default', 'enabled': True, 'configured': True, 'linked': True,
               'running': True, 'connected': True, 'probe': {'ok': True}}
    account.update(changes)
    return {'channelAccounts': {'zalouser': [account]}}


class NewMemberTests(unittest.TestCase):
    def test_owner_permissions_and_group_scope(self):
        settings = {'member': 'fixture', 'telegram_token': 'dummy-token', 'api_key': 'dummy-key',
                    'base_url': 'https://example.invalid/v1', 'model': 'test',
                    'owner_ids': ['123456'], 'group_id': '-100123456'}
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            settings_path = root / 'settings.json'
            settings_path.write_text(json.dumps(settings))
            subprocess.run([sys.executable, str(RELEASE / 'configure.py'), '--settings', str(settings_path),
                            '--root', str(root / 'state')], check=True, capture_output=True)
            config = json.loads((root / 'state/openclaw.json').read_text())
        telegram = config['channels']['telegram']
        self.assertEqual(telegram['execApprovals'], {'enabled': 'auto', 'approvers': ['123456'], 'target': 'dm'})
        self.assertEqual(config['tools']['elevated']['allowFrom']['telegram'], ['123456'])
        self.assertEqual(config['commands']['ownerAllowFrom'], ['telegram:123456'])
        self.assertEqual(list(telegram['accounts']['fixture']['groups']), ['-100123456'])
        self.assertEqual(config['tools']['profile'], 'full')

    def test_private_zalo_setup_does_not_open_dm_or_groups(self):
        config = zalo_config.update({}, False, True)
        zalo = config['channels']['zalouser']
        for policy in (zalo, zalo['accounts']['default']):
            self.assertEqual(policy['dmPolicy'], 'pairing')
            self.assertNotIn('*', policy['allowFrom'])
            self.assertNotIn('groups', policy)

    def test_private_zalo_dm_and_open_groups(self):
        config = zalo_config.update({}, True, True)
        zalo = config['channels']['zalouser']
        for policy in (zalo, zalo['accounts']['default']):
            self.assertEqual(policy['dmPolicy'], 'pairing')
            self.assertNotIn('*', policy['allowFrom'])
            self.assertEqual(policy['groupPolicy'], 'open')
            self.assertIn('*', policy['groupAllowFrom'])
            self.assertFalse(policy['groups']['*']['requireMention'])
            self.assertEqual(policy['groups']['*']['tools']['allow'], ['*'])

    def test_docker_installer_requests_private_dm_and_open_groups(self):
        installer = (RELEASE / 'install.sh').read_text()
        self.assertIn('--apply --defer-protection --private-dm --open-groups', installer)

    def test_recovery_requires_explicit_linked_status_and_probe(self):
        self.assertEqual(recovery.classify(status()), 'healthy')
        self.assertEqual(recovery.classify(status(connected=False)), 'unhealthy')
        self.assertEqual(recovery.classify(status(linked=False)), 'not_ready')
        self.assertEqual(recovery.classify(status(probe={})), 'unknown')
        self.assertEqual(recovery.classify(status(lastError='session expired')), 'not_ready')
        self.assertEqual(recovery.classify({}), 'unknown')

    def test_recovery_never_restarts_on_ambiguous_or_unlinked_status(self):
        for result in ('unknown', 'not_ready'):
            with self.subTest(result=result), mock.patch.object(sys, 'argv', ['check', '--member', 'fixture']), \
                    mock.patch.object(recovery.Path, 'exists', return_value=False), \
                    mock.patch.object(recovery, 'probe', return_value=result), \
                    mock.patch.object(recovery.subprocess, 'run') as run:
                self.assertEqual(recovery.main(), 1)
                run.assert_not_called()

    def test_recovery_requires_two_faults_and_respects_dry_run(self):
        with mock.patch.object(sys, 'argv', ['check', '--member', 'fixture', '--dry-run']), \
                mock.patch.object(recovery.Path, 'exists', return_value=False), \
                mock.patch.object(recovery, 'probe', side_effect=['unhealthy', 'unhealthy']), \
                mock.patch.object(recovery.time, 'sleep'), mock.patch.object(recovery, 'read_last_attempt', return_value=0), \
                mock.patch.object(recovery.subprocess, 'run') as run:
            self.assertEqual(recovery.main(), 1)
            run.assert_not_called()


if __name__ == '__main__':
    unittest.main()
