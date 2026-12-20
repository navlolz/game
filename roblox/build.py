#!/usr/bin/env python3
"""Packs the Luau sources in src/ into FishStoreTycoon.rbxlx (open it in Roblox Studio),
and writes sourcemap.json (for the luau-lsp checker) and default.project.json (for Rojo users)."""
import json, os, html

ROOT = os.path.dirname(os.path.abspath(__file__))
_ref = [0]

def ref():
    _ref[0] += 1
    return "RBX%08X" % _ref[0]

def src(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        s = f.read()
    assert "]]>" not in s, path + " contains ]]>"
    return s

# tree: (class, name, source-path or None, children)
TREE = [
    ("ReplicatedStorage", "ReplicatedStorage", None, [
        ("Folder", "FishStore", None, [
            ("ModuleScript", "Config", "src/shared/Config.lua", []),
            ("ModuleScript", "FishModel", "src/shared/FishModel.lua", []),
        ]),
    ]),
    ("ServerScriptService", "ServerScriptService", None, [
        ("Script", "FishStoreServer", "src/server/init.server.lua", [
            ("ModuleScript", "Builder", "src/server/Builder.lua", []),
            ("ModuleScript", "Npc", "src/server/Npc.lua", []),
            ("ModuleScript", "Save", "src/server/Save.lua", []),
            ("ModuleScript", "Stores", "src/server/Stores.lua", []),
            ("ModuleScript", "Customers", "src/server/Customers.lua", []),
        ]),
    ]),
    ("StarterPlayer", "StarterPlayer", None, [
        ("StarterPlayerScripts", "StarterPlayerScripts", None, [
            ("LocalScript", "FishStoreClient", "src/client/Client.client.lua", []),
        ]),
    ]),
]

def item(node, depth):
    cls, name, path, kids = node
    pad = "  " * depth
    out = [f'{pad}<Item class="{cls}" referent="{ref()}">', f'{pad}  <Properties>',
           f'{pad}    <string name="Name">{html.escape(name)}</string>']
    if path:
        out.append(f'{pad}    <ProtectedString name="Source"><![CDATA[{src(path)}]]></ProtectedString>')
    out.append(f'{pad}  </Properties>')
    for k in kids:
        out.append(item(k, depth + 1))
    out.append(f'{pad}</Item>')
    return "\n".join(out)

xml = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">']
xml += [item(n, 1) for n in TREE]
xml.append('</roblox>')
with open(os.path.join(ROOT, "FishStoreTycoon.rbxlx"), "w", encoding="utf-8") as f:
    f.write("\n".join(xml) + "\n")

def smap(node):
    cls, name, path, kids = node
    d = {"name": name, "className": cls}
    if path:
        d["filePaths"] = [path]
    if kids:
        d["children"] = [smap(k) for k in kids]
    return d
with open(os.path.join(ROOT, "sourcemap.json"), "w") as f:
    json.dump({"name": "Game", "className": "DataModel", "children": [smap(n) for n in TREE]}, f, indent=1)

project = {"name": "FishStoreTycoon", "tree": {"$className": "DataModel",
    "ReplicatedStorage": {"FishStore": {"$path": "src/shared"}},
    "ServerScriptService": {"FishStoreServer": {"$path": "src/server"}},
    "StarterPlayer": {"StarterPlayerScripts": {"FishStoreClient": {"$path": "src/client"}}}}}
with open(os.path.join(ROOT, "default.project.json"), "w") as f:
    json.dump(project, f, indent=2)
print("wrote FishStoreTycoon.rbxlx, sourcemap.json, default.project.json")
