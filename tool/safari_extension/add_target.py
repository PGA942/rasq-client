#!/usr/bin/env python3
"""ios/Runner.xcodeproj に RASQ オートリダイレクトの Safari 拡張のターゲット (RasqRedirect, D-606) を足す。

xcodeproj(Ruby)で保存すると全体が並べ直されるので、決まった id の項目を節の終わりへ書き足すだけにする。
2 度目は何もしない。  python3 tool/safari_extension/add_target.py [project.pbxproj]
"""
import sys

ID = lambda n: f"5AFA11000000000000000{n:03d}"
APPEX, HANDLER, RESGROUP, INFO, XCCONFIG = ID(1), ID(2), ID(3), ID(4), ID(5)
BF_EMBED, BF_HANDLER = ID(11), ID(12)
# 拡張の中身(Resources/ の直下)。iOS の拡張は平らな束で、Safari は束の直下の manifest.json を読むので、
# Resources をフォルダごと(Resources/ のまま)ではなく、直下の 1 つずつを束の直下へ写す。フォルダは青いフォルダ(中身ごと)。
RES_ITEMS = [  # (名前, 種類, ファイルの id, 写す id)
    ("manifest.json", "text.json", ID(6), ID(13)),
    ("_locales", "folder", ID(7), ID(14)),
    ("icons", "folder", ID(8), ID(15)),
    ("src", "folder", ID(9), ID(16)),
]
GROUP, SOURCES, FRAMEWORKS, RESPHASE = ID(21), ID(22), ID(23), ID(24)
TARGET, PROXY, DEP, CFGLIST = ID(31), ID(32), ID(33), ID(34)
CFG = {"Debug": ID(41), "Release": ID(42), "Profile": ID(43)}


def config(name):
    validate = "\t\t\t\tVALIDATE_PRODUCT = YES;\n" if name != "Debug" else ""
    return f"""\t\t{CFG[name]} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbaseConfigurationReference = {XCCONFIG} /* RasqRedirect.xcconfig */;
\t\t\tbuildSettings = {{
\t\t\t\tAPPLICATION_EXTENSION_API_ONLY = YES;
\t\t\t\tCLANG_ENABLE_OBJC_WEAK = NO;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = RasqRedirect/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.example.rasqClient.RasqRedirect;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSKIP_INSTALL = YES;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
{validate}\t\t\t}};
\t\t\tname = {name};
\t\t}};
"""


def phase(pid, isa, name, files):
    body = "".join(f"\t\t\t\t{f},\n" for f in files)
    return f"""\t\t{pid} /* {name} */ = {{
\t\t\tisa = {isa};
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{body}\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""


END = {
    "PBXBuildFile": f"""\t\t{BF_EMBED} /* RasqRedirect.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {APPEX} /* RasqRedirect.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};
\t\t{BF_HANDLER} /* SafariWebExtensionHandler.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {HANDLER} /* SafariWebExtensionHandler.swift */; }};
""" + "".join(f"\t\t{bf} /* {n} in Resources */ = {{isa = PBXBuildFile; fileRef = {fr} /* {n} */; }};\n" for n, _, fr, bf in RES_ITEMS),
    "PBXContainerItemProxy": f"""\t\t{PROXY} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = 97C146E61CF9000F007C117D /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {TARGET};
\t\t\tremoteInfo = RasqRedirect;
\t\t}};
""",
    "PBXFileReference": f"""\t\t{APPEX} /* RasqRedirect.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = RasqRedirect.appex; sourceTree = BUILT_PRODUCTS_DIR; }};
\t\t{HANDLER} /* SafariWebExtensionHandler.swift */ = {{isa = PBXFileReference; includeInIndex = 1; lastKnownFileType = sourcecode.swift; path = SafariWebExtensionHandler.swift; sourceTree = "<group>"; }};
\t\t{INFO} /* Info.plist */ = {{isa = PBXFileReference; includeInIndex = 1; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};
\t\t{XCCONFIG} /* RasqRedirect.xcconfig */ = {{isa = PBXFileReference; includeInIndex = 1; lastKnownFileType = text.xcconfig; path = RasqRedirect.xcconfig; sourceTree = "<group>"; }};
""" + "".join(f"\t\t{fr} /* {n} */ = {{isa = PBXFileReference; lastKnownFileType = {t}; path = {n}; sourceTree = \"<group>\"; }};\n" for n, t, fr, _ in RES_ITEMS),
    "PBXFrameworksBuildPhase": phase(FRAMEWORKS, "PBXFrameworksBuildPhase", "Frameworks", []),
    "PBXGroup": f"""\t\t{GROUP} /* RasqRedirect */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{HANDLER} /* SafariWebExtensionHandler.swift */,
\t\t\t\t{INFO} /* Info.plist */,
\t\t\t\t{XCCONFIG} /* RasqRedirect.xcconfig */,
\t\t\t\t{RESGROUP} /* Resources */,
\t\t\t);
\t\t\tpath = RasqRedirect;
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{RESGROUP} /* Resources */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
""" + "".join(f"\t\t\t\t{fr} /* {n} */,\n" for n, _, fr, _ in RES_ITEMS) + """\t\t\t);
\t\t\tpath = Resources;
\t\t\tsourceTree = "<group>";
\t\t};
""",
    "PBXNativeTarget": f"""\t\t{TARGET} /* RasqRedirect */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {CFGLIST} /* Build configuration list for PBXNativeTarget "RasqRedirect" */;
\t\t\tbuildPhases = (
\t\t\t\t{SOURCES} /* Sources */,
\t\t\t\t{FRAMEWORKS} /* Frameworks */,
\t\t\t\t{RESPHASE} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = RasqRedirect;
\t\t\tproductName = RasqRedirect;
\t\t\tproductReference = {APPEX} /* RasqRedirect.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t}};
""",
    "PBXResourcesBuildPhase": phase(RESPHASE, "PBXResourcesBuildPhase", "Resources", [f"{bf} /* {n} in Resources */" for n, _, _, bf in RES_ITEMS]),
    "PBXSourcesBuildPhase": phase(SOURCES, "PBXSourcesBuildPhase", "Sources", [f"{BF_HANDLER} /* SafariWebExtensionHandler.swift in Sources */"]),
    "PBXTargetDependency": f"""\t\t{DEP} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\tname = RasqRedirect;
\t\t\ttarget = {TARGET} /* RasqRedirect */;
\t\t\ttargetProxy = {PROXY} /* PBXContainerItemProxy */;
\t\t}};
""",
    "XCBuildConfiguration": config("Debug") + config("Release") + config("Profile"),
    "XCConfigurationList": f"""\t\t{CFGLIST} /* Build configuration list for PBXNativeTarget "RasqRedirect" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{CFG["Debug"]} /* Debug */,
\t\t\t\t{CFG["Release"]} /* Release */,
\t\t\t\t{CFG["Profile"]} /* Profile */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
""",
}

# 既存の並びのすぐ後ろに足す行(ScreenGlimpseBroadcast の隣)。
AFTER = [
    ("\t\t\t\tB22900AA1F95D93BDB17F7A1 /* ScreenGlimpseBroadcast */,\n", f"\t\t\t\t{GROUP} /* RasqRedirect */,\n"),  # main group
    ("\t\t\t\tF8EBCDFB4B06B8955A553EB7 /* ScreenGlimpseBroadcast.appex */,\n", f"\t\t\t\t{APPEX} /* RasqRedirect.appex */,\n"),  # Products
    ("\t\t\t\t249513B7ADB93E232246592F /* ScreenGlimpseBroadcast.appex in Embed Foundation Extensions */,\n", f"\t\t\t\t{BF_EMBED} /* RasqRedirect.appex in Embed Foundation Extensions */,\n"),
    ("\t\t\t\t87BB3ED27FC8F3A7EC81ADBF /* PBXTargetDependency */,\n", f"\t\t\t\t{DEP} /* PBXTargetDependency */,\n"),  # Runner の依存
    ("\t\t\t\tD788007538232DF3836DC0F7 /* ScreenGlimpseBroadcast */,\n", f"\t\t\t\t{TARGET} /* RasqRedirect */,\n"),  # project の targets
]


def patch(text):
    if TARGET in text:
        return text
    for section, block in END.items():
        marker = f"/* End {section} section */"
        assert text.count(marker) == 1, marker
        text = text.replace(marker, block + marker)
    for anchor, line in AFTER:
        assert text.count(anchor) == 1, anchor
        text = text.replace(anchor, anchor + line)
    return text


if __name__ == "__main__":
    path = sys.argv[1] if len(sys.argv) > 1 else "ios/Runner.xcodeproj/project.pbxproj"
    with open(path) as f:
        src = f.read()
    out = patch(src)
    if out == src:
        print("already has RasqRedirect")
    else:
        with open(path, "w") as f:
            f.write(out)
        print("added RasqRedirect")
