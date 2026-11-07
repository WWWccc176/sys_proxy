#!/usr/bin/python3
"""Offline checks: monthly boundaries, retry behavior, restore boundaries and archive safety."""
from datetime import datetime, timezone
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest
from unittest import mock
import urllib.error
from zoneinfo import ZoneInfo

ROOT=Path(__file__).resolve().parents[1]
def load(name):
    spec=importlib.util.spec_from_file_location(name,ROOT/'scripts'/(name+'.py'))
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
snapshot=load('snapshot');restore=load('restore')


class SnapshotChecks(unittest.TestCase):
    def test_monthly_and_year_boundaries(self):
        self.assertFalse(snapshot.due('2026-11',datetime(2026,11,30)))
        self.assertTrue(snapshot.due('2026-11',datetime(2026,12,1)))
        self.assertTrue(snapshot.due('2026-12',datetime(2027,1,1)))
        self.assertTrue(snapshot.due(None,datetime(2026,11,7)))

    def test_shanghai_month_boundary(self):
        now=datetime(2027,1,31,16,1,tzinfo=timezone.utc).astimezone(ZoneInfo('Asia/Shanghai'))
        self.assertEqual(now.strftime('%Y-%m-%d'),'2027-02-01')
        self.assertTrue(snapshot.due('2027-01',now))

    def test_failed_push_retains_pending_and_old_month(self):
        with tempfile.TemporaryDirectory() as d:
            state=Path(d);(state/'state.json').write_text('{"month":"2026-10"}')
            pending={'month':'2026-11','version':'2026-11-07','commit':'a'*40}
            (state/'pending.json').write_text(json.dumps(pending))
            with mock.patch.object(snapshot,'STATE',state),mock.patch.object(snapshot,'require_private'),mock.patch.object(snapshot,'audit'),mock.patch.object(snapshot,'git',side_effect=subprocess.CalledProcessError(1,['git','push'])):
                with self.assertRaises(subprocess.CalledProcessError):snapshot.publish(pending)
            self.assertTrue((state/'pending.json').exists())
            self.assertEqual(json.loads((state/'state.json').read_text())['month'],'2026-10')

    def test_success_marks_month_after_atomic_push(self):
        with tempfile.TemporaryDirectory() as d:
            state=Path(d);pending={'month':'2026-11','version':'2026-11-07','commit':'a'*40}
            (state/'pending.json').write_text(json.dumps(pending))
            with mock.patch.object(snapshot,'STATE',state),mock.patch.object(snapshot,'require_private'),mock.patch.object(snapshot,'audit'),mock.patch.object(snapshot,'git') as git:
                snapshot.publish(pending)
            self.assertIn('--atomic',git.call_args.args)
            self.assertEqual(git.call_args.kwargs['timeout'],snapshot.POLICY.get('push_timeout_seconds',900))
            self.assertIn(pending['commit']+':refs/heads/main',git.call_args.args)
            self.assertFalse((state/'pending.json').exists())
            self.assertEqual(json.loads((state/'state.json').read_text())['month'],'2026-11')

    def test_public_repository_blocks_upload(self):
        remote=mock.Mock(stdout=snapshot.POLICY['remote']+'\n')
        response=io.BytesIO(b'{"private":false}')
        with mock.patch.object(snapshot,'git',return_value=remote),mock.patch.object(snapshot.urllib.request,'urlopen',return_value=response):
            with self.assertRaisesRegex(RuntimeError,'PUBLIC'):snapshot.require_private()

    def test_private_requires_authenticated_ssh_and_api_404(self):
        remote=mock.Mock(stdout=snapshot.POLICY['remote']+'\n')
        error=urllib.error.HTTPError('https://api.github.com/',404,'Not Found',{},None)
        with mock.patch.object(snapshot,'git',return_value=remote) as git,mock.patch.object(snapshot.urllib.request,'urlopen',side_effect=error):snapshot.require_private()
        error.close()
        self.assertEqual(git.call_count,2)

    def test_archive_cannot_escape_or_traverse_links(self):
        for attack in ('../escape','link'):
            with self.subTest(attack=attack),tempfile.TemporaryDirectory() as d:
                root=Path(d);stage=root/'stage';stage.mkdir();archive=root/'a.tar'
                with tarfile.open(archive,'w') as out:
                    if attack=='link':
                        info=tarfile.TarInfo('system/etc/link');info.type=tarfile.SYMTYPE;info.linkname=str(root/'outside');out.addfile(info)
                        name='system/etc/link/payload'
                    else:name='../escape'
                    info=tarfile.TarInfo(name);info.size=1;out.addfile(info,io.BytesIO(b'x'))
                with self.assertRaises(RuntimeError):snapshot.unpack_system(archive,stage)
                self.assertFalse((root/'escape').exists());self.assertFalse((root/'outside').exists())

    def test_key_detection_does_not_remove_documentation_or_exporter(self):
        self.assertIsNotNone(snapshot.PRIVATE.search(b'-' * 5 + b'BEGIN OPENSSH PRIVATE KEY' + b'-' * 5))
        self.assertIsNone(snapshot.PRIVATE.search(b'<magic value="-----BEGIN PRIVATE KEY-----" />'))
        self.assertIsNone(snapshot.PRIVATE.search((ROOT/'scripts/export-system.py').read_bytes()))

    def test_restore_never_overwrites_disk_or_identity(self):
        for name in ('etc/fstab','etc/crypttab','etc/hostname','etc/passwd','etc/shadow','etc/ssh/ssh_host_ed25519_key'):
            self.assertFalse(restore.selected_system(name,True))
        self.assertTrue(restore.selected_system('etc/pam.d/hyprlock',False))
        self.assertFalse(restore.selected_system('etc/modprobe.d/mhwd-gpu.conf',False))
        self.assertTrue(restore.selected_system('etc/modprobe.d/mhwd-gpu.conf',True))

    def test_home_paths_rebased_and_binary_untouched(self):
        machine={'home':'/home/original','user':'original','uid':1000}
        self.assertEqual(restore.rebase(b'Exec=/home/original/.local/bin/test',machine,Path('/home/new')),
                         b'Exec=/home/new/.local/bin/test')
        self.assertEqual(restore.rebase(b'\xff\x00',machine,Path('/home/new')),b'\xff\x00')

    def test_exported_software_inventories_do_not_pin_versions(self):
        p=ROOT/'inventory/npm-global.json'
        if not p.exists():self.skipTest('Snapshot not captured yet')
        for item in json.loads(p.read_text()):self.assertNotIn('version',item)
        for item in json.loads((ROOT/'inventory/dsh-profiles.json').read_text()):self.assertIsInstance(item['packages'],list)
        for name in ('packages-all-names','packages-native','packages-foreign'):
            for line in (ROOT/'inventory'/(name+'.txt')).read_text().splitlines():self.assertEqual(len(line.split()),1)
        self.assertFalse((ROOT/'inventory/packages-all.txt').exists())


if __name__=='__main__':unittest.main(verbosity=2)
