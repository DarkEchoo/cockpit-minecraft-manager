#!/usr/bin/env python3
"""Tests for the optional portable AIO without a running Minecraft service."""
import importlib.machinery
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

HELPER=Path(__file__).resolve().parents[1]/'backend/cockpit-minecraft-admin-aio'
loader=importlib.machinery.SourceFileLoader('portable_aio',str(HELPER))
spec=importlib.util.spec_from_loader(loader.name,loader)
aio=importlib.util.module_from_spec(spec)
loader.exec_module(aio)


class StubCore:
    def __init__(self,folder):
        self.folder=folder
        self.calls=[]
    def registry(self):
        return {'test-one':{'path':str(self.folder),'type':'purpur','version':'1.21.8'}}
    def service_name(self,server):
        if server != 'test-one':
            raise ValueError('unknown server')
        return 'mc-managed-test-one.service'
    def state(self,unit):
        return 'active'
    def rcon_command(self,server,cmd):
        self.calls.append((server,cmd))
        return ''


class PortableAioTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)/'test-one'
        self.root.mkdir()
        (self.root/'plugins').mkdir()
        self.core=StubCore(self.root)
        self.audit=Path(self.temp.name)/'secure'/'audit.jsonl'
        self.patcher=patch.object(aio,'AUDIT',self.audit)
        self.patcher.start()
        self.addCleanup(self.patcher.stop)
    def test_identity_never_assumed_from_username_only(self):
        (self.root/'usercache.json').write_text(json.dumps([{
            'name':'Alice1','uuid':'123e4567-e89b-12d3-a456-426614174000'
        }]))
        aio.audit_entry('test-one','warn','Alice1','unconfirmed-empty-response','test')
        report=aio.profiles(self.root,'test-one','Alice')
        self.assertEqual(len(report['players']),1)
        self.assertIn('NOT verified',report['identity_note'])
        self.assertIsNone(report['audit']['entries'][0]['uuid'])
    def test_search_scoped_to_server(self):
        aio.audit_entry('test-one','warn','Alice1','response-received')
        aio.audit_entry('other','ban','Alice1','response-received')
        self.assertEqual(aio.history('test-one','Alice1')['matched_in_scan'],1)
        self.assertEqual(aio.history('test-one')['matched_in_scan'],1)
        self.assertEqual(aio.history('test-one',kind='ban')['matched_in_scan'],0)
    def test_strict_player_and_duration(self):
        (self.root/'plugins'/'Essentials').mkdir()
        with self.assertRaises(ValueError):
            aio.staff_command(self.core,'test-one',self.root,'tempban','Alice1','90d','spam')
        with self.assertRaises(ValueError):
            aio.staff_command(self.core,'test-one',self.root,'ban','Alice 1','','bad behavior')
        result=aio.staff_command(self.core,'test-one',self.root,'tempban','Alice1','2h','rule violation')
        self.assertEqual(result['status'],'unconfirmed-empty-response')
        self.assertEqual(self.core.calls[-1][1],'essentials:tempban Alice1 2h rule violation')
    def test_server_specific_tab_preserves_backup(self):
        p=self.root/'plugins'/'TAB'
        p.mkdir()
        config=p/'config.yml'
        config.write_text('scoreboard-teams:\n  sorting-types:\n    - "GROUPS:moderator,member,default"\n')
        self.assertEqual(aio.tab_order(self.root),['moderator','member','default'])
        response=aio.save_tab(self.core,'test-one',self.root,'member,moderator,default')
        self.assertEqual(response['status'],'config-saved')
        self.assertEqual(aio.tab_order(self.root),['member','moderator','default'])
        self.assertEqual(len(list(p.glob('*.bak'))),1)
        with self.assertRaises(ValueError):
            aio.save_tab(self.core,'test-one',self.root,'owner,member,default')
    def test_rejects_intermediate_plugin_symlink(self):
        target=Path(self.temp.name)/'elsewhere'
        target.mkdir()
        (target/'config.yml').write_text('sorting-types: []')
        (self.root/'plugins'/'TAB').symlink_to(target, target_is_directory=True)
        with self.assertRaises(ValueError):
            aio.tab_order(self.root)

    def test_unsupported_integrations_disabled(self):
        overview=aio.server_status(self.core,'test-one',self.root,self.core.registry()['test-one'])
        self.assertEqual(overview['ranks']['groups'],[])
        self.assertFalse(overview['ranks']['luckperms_available'])
        self.assertFalse(overview['ranks']['tab_available'])
        self.assertFalse(overview['has_novaac'])
    def test_simple_plugin_duplicate(self):
        import zipfile
        for file in ['first.jar','second.jar']:
            with zipfile.ZipFile(self.root/'plugins'/file,'w') as z:
                z.writestr('plugin.yml','name: SamePlugin\nversion: 1.0\n')
        report=aio.plugin_report(self.root)
        self.assertEqual(len(report['items']),2)
        self.assertTrue(any('Duplicate plugin ID' in x for x in report['warnings']))
    def test_jar_update_fails_closed_without_verified_restic(self):
        (self.root/'server.jar').write_bytes(b'MOCK-SERVER-JAR')
        data=self.core.registry()['test-one']
        # This stub has no Restic repository configuration; preflight must deny.
        result=aio.jar_preflight(self.core,'test-one',self.root,data)
        self.assertFalse(result['ready'])
        self.assertTrue(any('Restic' in issue for issue in result['problems']))
        with self.assertRaises(ValueError):
            aio.jar_update(self.core,'test-one',self.root,data,'not-a-sha')
        with self.assertRaises(ValueError):
            aio.jar_rollback(self.core,'test-one',self.root,data,'../evil.jar','0'*64)

    def test_no_legacy_or_unknown_server(self):
        with self.assertRaises(ValueError):
            aio.selected(self.core,'neoforge')
        with self.assertRaises(ValueError):
            aio.selected(self.core,'other')


if __name__=='__main__':
    unittest.main()
