"""A small writer of LDtk projects, for the test levels and the demo. What it writes has no auto-layer tiles yet:
LDtk works them out when it opens and saves the file (tools/ldtk_save.mjs). The low `appBuildId` makes it write all of the
file anew: otherwise it copies levels that nobody changed."""
import json, os, random, uuid

VERSION = "1.5.3"


class Project:
    def __init__(self, seed, layout="Free", worlds=False, external=False, pictures="None", grid=16, colour="#30344C", level_colour="#5B6EA8"):
        self.rnd, self.n = random.Random(seed), 0
        self.layers, self.entities, self.sets, self.enums, self.fields = [], [], [], [], []
        self.layout, self.multi, self.external, self.pictures, self.grid = layout, worlds, external, pictures, grid
        self.colour, self.level_colour = colour, level_colour
        self.worlds, self.levels = [], []

    def uid(self):
        self.n += 1
        return self.n

    def iid(self):
        return str(uuid.UUID(int=self.rnd.getrandbits(128), version=4))

    def tileset(self, name, path, width, height, grid, spacing=0, padding=0, tags=None, data=None, enum=None):
        count = lambda size: (size - padding * 2 + spacing) // (grid + spacing)
        s = {"__cWid": count(width), "__cHei": count(height), "identifier": name, "uid": self.uid(), "relPath": path, "embedAtlas": None, "pxWid": width, "pxHei": height,
             "tileGridSize": grid, "spacing": spacing, "padding": padding, "tags": [], "tagsSourceEnumUid": enum["uid"] if enum else None,
             "enumTags": [{"enumValueId": k, "tileIds": v} for k, v in (tags or {}).items()], "customData": [{"tileId": k, "data": v} for k, v in (data or {}).items()],
             "savedSelections": [], "cachedPixelData": None}
        self.sets.append(s)
        return s

    def enum(self, name, values):
        """values: {name: (colour number, tile or None)}"""
        e = {"identifier": name, "uid": self.uid(), "values": [{"id": k, "tileRect": t, "color": c} for k, (c, t) in values.items()], "iconTilesetUid": None,
             "externalRelPath": None, "externalFileChecksum": None, "tags": []}
        self.enums.append(e)
        return e

    def rect(self, tileset, tile, across=1, down=1):
        g, k = tileset["tileGridSize"], tileset["tileGridSize"] + tileset["spacing"]
        return {"tilesetUid": tileset["uid"], "x": tileset["padding"] + tile % tileset["__cWid"] * k, "y": tileset["padding"] + tile // tileset["__cWid"] * k, "w": g * across, "h": g * down}

    def layer(self, name, kind, tileset=None, values=(), groups=(), source=None, **more):
        """values: (number, name, colour, group number). The first layer that is made is the topmost one."""
        l = {"__type": kind, "identifier": name, "type": kind, "uid": self.uid(), "doc": None, "uiColor": None, "gridSize": self.grid, "guideGridWid": 0, "guideGridHei": 0,
             "displayOpacity": 1, "inactiveOpacity": 1, "hideInList": False, "hideFieldsWhenInactive": True, "canSelectWhenInactive": True, "renderInWorldView": True,
             "pxOffsetX": 0, "pxOffsetY": 0, "parallaxFactorX": 0, "parallaxFactorY": 0, "parallaxScaling": True, "requiredTags": [], "excludedTags": [],
             "autoTilesKilledByOtherLayerUid": None, "uiFilterTags": [], "useAsyncRender": False,
             "intGridValues": [{"value": v[0], "identifier": v[1], "color": v[2], "tile": None, "groupUid": v[3] if len(v) > 3 else 0} for v in values],
             "intGridValuesGroups": [{"uid": i + 1, "identifier": g, "color": None} for i, g in enumerate(groups)], "autoRuleGroups": [],
             "autoSourceLayerDefUid": source["uid"] if source else None, "tilesetDefUid": tileset["uid"] if tileset else None, "tilePivotX": 0, "tilePivotY": 0, "biomeFieldUid": None}
        l.update(more)
        self.layers.append(l)
        return l

    def rules(self, layer, name, rules):
        """rules: (tiles, pattern, options). The pattern: rows of numbers, 0 anything, 1 this value, -1 not this value."""
        out = []
        for tiles, pattern, more in rules:
            size = int(len(pattern) ** 0.5 + 0.5)
            r = {"uid": self.uid(), "active": True, "size": size, "tileRectsIds": [t if isinstance(t, list) else [t] for t in tiles], "alpha": 1, "chance": 1, "breakOnMatch": False,
                 "pattern": list(pattern), "flipX": False, "flipY": False, "xModulo": 1, "yModulo": 1, "xOffset": 0, "yOffset": 0, "tileXOffset": 0, "tileYOffset": 0,
                 "tileRandomXMin": 0, "tileRandomXMax": 0, "tileRandomYMin": 0, "tileRandomYMax": 0, "checker": "None", "tileMode": "Single", "pivotX": 0, "pivotY": 0,
                 "outOfBoundsValue": None, "invalidated": False, "perlinActive": False, "perlinSeed": self.rnd.randrange(9999999), "perlinScale": 0.2, "perlinOctaves": 2}
            r.update(more)
            out.append(r)
        layer["autoRuleGroups"].append({"uid": self.uid(), "name": name, "color": None, "icon": None, "active": True, "isOptional": False, "rules": out, "usesWizard": False,
                                        "requiredBiomeValues": [], "biomeRequirementMode": 0})

    def field(self, name, kind, array=False, enum=None, null=True, **more):
        """kind: Int, Float, Bool, String, Text (several lines), Color, Point, Path, EntityRef, Tile, Enum"""
        plain = {"Text": "Multilines", "Path": "FilePath", "Enum": "LocalEnum." + (enum["identifier"] if enum else "")}.get(kind, kind)
        f = {"identifier": name, "doc": None, "__type": "Array<%s>" % plain if array else plain, "uid": self.uid(), "type": "F_Enum(%d)" % enum["uid"] if enum else "F_" + kind,
             "isArray": array, "canBeNull": null, "arrayMinLength": None, "arrayMaxLength": None, "editorDisplayMode": "Hidden", "editorDisplayScale": 1, "editorDisplayPos": "Above",
             "editorLinkStyle": "CurvedArrow", "editorDisplayColor": None, "editorAlwaysShow": False, "editorShowInWorld": True, "editorCutLongValues": True, "editorTextSuffix": None,
             "editorTextPrefix": None, "useForSmartColor": False, "exportToToc": False, "searchable": False, "min": None, "max": None, "regex": None, "acceptFileTypes": None,
             "defaultOverride": None, "textLanguageMode": None, "symmetricalRef": False, "autoChainRef": False, "allowOutOfLevelRef": True, "allowedRefs": "Any",
             "allowedRefsEntityUid": None, "allowedRefTags": [], "tilesetUid": None}
        f.update(more)
        return f

    def value(self, f, v):
        kind = f["type"]
        if v is None:
            return None
        if kind in ("F_Int", "F_Float", "F_Bool"):
            return {"id": "V_" + kind[2:], "params": [v]}
        if kind == "F_Color":
            return {"id": "V_Int", "params": [int(v[1:], 16)]}
        if kind == "F_Tile":
            return {"id": "V_String", "params": ["%d,%d,%d,%d" % (v["x"], v["y"], v["w"], v["h"])]}
        if kind == "F_Point":
            return {"id": "V_String", "params": ["%d,%d" % v]}
        return {"id": "V_String", "params": [v]}

    def instances(self, fields, values):
        out = []
        for f in fields:
            v = values.get(f["identifier"], [] if f["isArray"] else None)
            out.append({"__identifier": f["identifier"], "__type": f["__type"], "__value": None, "__tile": None, "defUid": f["uid"],
                        "realEditorValues": [self.value(f, x) for x in (v if f["isArray"] else [v])]})
        return out

    def entity(self, name, width, height, colour, fields=(), tile=None, **more):
        e = {"identifier": name, "uid": self.uid(), "tags": [], "exportToToc": False, "allowOutOfBounds": True, "doc": None, "width": width, "height": height, "resizableX": True,
             "resizableY": True, "minWidth": None, "maxWidth": None, "minHeight": None, "maxHeight": None, "keepAspectRatio": False, "tileOpacity": 1, "fillOpacity": 0.3,
             "lineOpacity": 1, "hollow": False, "color": colour, "renderMode": "Tile" if tile else "Rectangle", "showName": True, "tilesetId": tile["tilesetUid"] if tile else None,
             "tileRenderMode": "FitInside", "tileRect": tile, "uiTileRect": None, "nineSliceBorders": [], "maxCount": 0, "limitScope": "PerLevel", "limitBehavior": "MoveLastOne",
             "pivotX": 0, "pivotY": 0, "fieldDefs": list(fields)}
        e.update(more)
        self.entities.append(e)
        return e

    def world(self, name, layout):
        w = {"iid": self.iid(), "identifier": name, "defaultLevelWidth": 256, "defaultLevelHeight": 256, "worldGridWidth": 256, "worldGridHeight": 256, "worldLayout": layout, "levels": []}
        self.worlds.append(w)
        return w

    def level(self, name, x, y, width, height, content, world=None, depth=0, colour=None, picture=None, place=None, pivot=(0.5, 0.5), fields=None):
        """content: {layer name: ...}: for Tiles (cell x, cell y, tile, flips), for IntGrid rows of numbers, for Entities the result of `thing`"""
        uid, out = self.uid(), []
        for d in self.layers:
            g = d["gridSize"]
            more = content.get("@" + d["identifier"], {})
            ox, oy = more.get("pxOffsetX", 0), more.get("pxOffsetY", 0)
            cw, ch = -(-(width - ox) // g), -(-(height - oy) // g)
            i = {"__identifier": d["identifier"], "__type": d["type"], "__cWid": cw, "__cHei": ch, "__gridSize": g, "__opacity": 1, "__pxTotalOffsetX": 0, "__pxTotalOffsetY": 0,
                 "__tilesetDefUid": None, "__tilesetRelPath": None, "iid": self.iid(), "levelId": uid, "layerDefUid": d["uid"], "pxOffsetX": ox, "pxOffsetY": oy, "visible": True,
                 "optionalRules": [], "intGridCsv": [], "autoLayerTiles": None, "seed": self.rnd.randrange(9999999), "overrideTilesetUid": None, "gridTiles": [], "entityInstances": []}
            i.update(more)
            c = content.get(d["identifier"])
            if d["type"] == "IntGrid":
                i["intGridCsv"] = [(c[y][x] if c and y < len(c) and x < len(c[y]) else 0) for y in range(ch) for x in range(cw)]
            elif d["type"] == "Tiles":
                i["gridTiles"] = [{"px": [t[0] * g, t[1] * g], "src": [0, 0], "f": t[3] if len(t) > 3 else 0, "t": t[2], "d": [t[1] * cw + t[0]], "a": 1} for t in c or []]
            elif d["type"] == "Entities":
                i["entityInstances"] = c or []
            out.append(i)
        l = {"identifier": name, "iid": self.iid(), "uid": uid, "worldX": x, "worldY": y, "worldDepth": depth, "pxWid": width, "pxHei": height, "__bgColor": colour or self.level_colour,
             "bgColor": colour, "useAutoIdentifier": False, "bgRelPath": picture, "bgPos": place, "bgPivotX": pivot[0], "bgPivotY": pivot[1], "__smartColor": "#FFFFFF", "__bgPos": None,
             "externalRelPath": None, "fieldInstances": self.instances(self.fields, fields or {}), "layerInstances": out, "__neighbours": []}
        (world["levels"] if world else self.levels).append(l)
        return l

    def thing(self, entity, x, y, fields=None, width=None, height=None, iid=None):
        return {"__identifier": entity["identifier"], "__grid": [0, 0], "__pivot": [0, 0], "__tags": [], "__tile": None, "__smartColor": "#FFFFFF", "iid": iid or self.iid(),
                "width": width or entity["width"], "height": height or entity["height"], "defUid": entity["uid"], "px": [x, y], "fieldInstances": self.instances(entity["fieldDefs"], fields or {})}

    def save(self, path):
        d = {"__header__": {"fileType": "LDtk Project JSON", "app": "LDtk", "doc": "https://ldtk.io/json", "schema": "https://ldtk.io/files/JSON_SCHEMA.json",
                            "appAuthor": "Sebastien 'deepnight' Benard", "appVersion": VERSION, "url": "https://ldtk.io"},
             "iid": self.iid(), "jsonVersion": VERSION, "appBuildId": 1, "nextUid": self.n + 1, "identifierStyle": "Free", "toc": [],
             "worldLayout": None if self.multi else self.layout, "worldGridWidth": None if self.multi else 256, "worldGridHeight": None if self.multi else 256,
             "defaultLevelWidth": None if self.multi else 256, "defaultLevelHeight": None if self.multi else 256, "defaultPivotX": 0, "defaultPivotY": 0, "defaultGridSize": self.grid,
             "defaultEntityWidth": 16, "defaultEntityHeight": 16, "bgColor": self.colour, "defaultLevelBgColor": self.level_colour, "minifyJson": True,
             "externalLevels": self.external, "exportTiled": False, "simplifiedExport": False, "imageExportMode": self.pictures, "exportLevelBg": True, "pngFilePattern": None,
             "backupOnSave": False, "backupLimit": 10, "backupRelPath": None, "levelNamePattern": "Level_%idx", "tutorialDesc": None, "customCommands": [],
             "flags": ["UseMultilinesType", "IgnoreBackupSuggest"] + (["MultiWorlds"] if self.multi else []),
             "defs": {"layers": self.layers, "entities": self.entities, "tilesets": self.sets, "enums": self.enums, "externalEnums": [], "levelFields": self.fields},
             "levels": self.levels, "worlds": self.worlds, "dummyWorldIid": self.iid()}
        folder = path[:path.rindex(".")]
        os.makedirs(folder if self.external else os.path.dirname(path) or ".", exist_ok=True)
        if self.external:   # LDtk only opens such a project when its level files are there
            for i, l in enumerate(self.levels + [l for w in self.worlds for l in w["levels"]]):
                l["externalRelPath"] = "%s/%04d-%s.ldtkl" % (os.path.basename(folder), i, l["identifier"])
                with open(os.path.join(os.path.dirname(path), l["externalRelPath"]), "w", encoding="utf-8", newline="\n") as f:
                    json.dump(l, f)
                l["layerInstances"] = None
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(d, f)
