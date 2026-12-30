"""Makes the script version of the playbook for virtual machines: the same steps, without AME Wizard or a reinstall.

Usage: python tools/script_version.py <root> <out.zip>      (needs PyYAML)

The steps are read from Configuration/main.yml and the wizard pages from playbook.conf, so both versions do the same.
A kind of step or a setting that Amethyst.ps1 does not know stops the build. Runs no project code.
"""
import hashlib, json, os, sys, zipfile
import xml.etree.ElementTree as ET
import yaml

KNOWN = {  # kind -> allowed settings
    'status': {'status', 'option'}, 'task': {'path'},
    'powerShell': {'command', 'exeDir', 'runas', 'wait', 'weight', 'handleExitCodes', 'option'},
    'cmd': {'command', 'exeDir', 'wait', 'handleExitCodes'},
    'run': {'exe', 'args', 'exeDir', 'weight', 'handleExitCodes'},
    'registryValue': {'path', 'value', 'type', 'data', 'operation', 'errorAction', 'option'},
    'registryKey': {'path', 'operation', 'errorAction'}, 'appx': {'name', 'type', 'option'},
    'taskKill': {'name', 'pathContains'}, 'service': {'name', 'operation', 'errorAction'}, 'file': {'path'}}


class Loader(yaml.SafeLoader): pass
Loader.add_multi_constructor('!', lambda l, suffix, node: {'kind': suffix.rstrip(':'), **l.construct_mapping(node, deep=True)})


def steps(root):
    out = []
    def read(rel, task):
        path = os.path.join(root, 'Configuration', rel.replace('\\', '/'))
        doc = yaml.load(open(path, encoding='ascii'), Loader=Loader)
        for a in doc['actions']:
            k = a.pop('kind')
            for x in ('wait', 'weight', 'runas'): a.pop(x, None)  # only matter to AME Wizard
            if k not in KNOWN or set(a) - KNOWN[k]:
                raise SystemExit(f'{rel}: cannot translate {k} {set(a) - KNOWN.get(k, set())}')
            if k == 'task':
                read(a['path'], os.path.splitext(os.path.basename(a['path'].replace('\\', '/')))[0]); continue
            if k == 'powerShell' and '"' in a['command']: raise SystemExit(f'{rel}: double quote in a command')
            if k == 'registryValue' and a.get('operation', 'add') == 'add' and a['type'] not in ('REG_DWORD', 'REG_SZ'):
                raise SystemExit(f"{rel}: type {a['type']}")
            if k == 'appx' and a['type'] != 'family': raise SystemExit(f"{rel}: appx type {a['type']}")
            if k == 'service' and a['operation'] != 'delete': raise SystemExit(f'{rel}: service {a["operation"]}')
            if 'handleExitCodes' in a: a['handleExitCodes'] = {str(c): v for c, v in a['handleExitCodes'].items()}
            out.append({'task': task, 'kind': k, **a})
    read('main.yml', 'main')
    return out


def pages(root):
    r = ET.parse(os.path.join(root, 'playbook.conf')).getroot(); out = []
    for p in r.find('FeaturePages'):
        opts = [{'name': o.find('Name').text, 'text': o.find('Text').text, 'on': o.get('IsChecked') == 'true'}
                for o in p.find('Options') if o.find('Name').text != 'install-browser']
        if opts:
            title = p.get('Description') or 'BROWSER - installs one of these. Choose none if you already have one.'
            out.append({'title': title, 'one': p.tag.startswith('Radio'), 'options': opts})
    return r.find('Version').text, [int(b.text) for b in r.find('SupportedBuilds')], out


if __name__ == '__main__':
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    root, target = sys.argv[1:]
    version, builds, pg = pages(root); st = steps(root)
    names = {o['name'] for p in pg for o in p['options']}
    used = {s['option'].lstrip('!') for s in st if 'option' in s}
    if used != names: raise SystemExit(f'options without a step or without a page: {used ^ names}')
    files = {}
    for d, _, fs in os.walk(os.path.join(root, 'Executables')):
        for f in fs:
            p = os.path.join(d, f)
            files[os.path.relpath(p, root).replace('/', '\\')] = open(p, 'rb').read()
    plan = json.dumps({'version': version, 'builds': builds, 'pages': pg, 'steps': st,
                       'files': {k: hashlib.sha256(v).hexdigest() for k, v in sorted(files.items())}}, indent=0)
    top = f'Amethyst OS v{version} VM script/'
    with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in ('Amethyst.ps1', 'Amethyst.cmd'): z.write(os.path.join(root, 'tools', f), top + f)
        z.writestr(top + 'plan.json', plan)
        for k, v in sorted(files.items()): z.writestr(top + k.replace('\\', '/'), v)
    print(f'{target}: v{version}, {len(st)} steps, {len(names)} options, {len(files)} files')
