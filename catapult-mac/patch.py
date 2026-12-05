#!/usr/bin/env python3
"""Changes to wxCatapult (github.com/openMSX/wxcatapult) to run it as a
macOS application bundle. Run it in the root of the wxCatapult source."""
import sys

def edit(path, old, new):
    s = open(path, encoding='utf-8').read()
    if old not in s:
        sys.exit(f"{path}: text to replace not found: {old[:60]!r}")
    open(path, 'w', encoding='utf-8').write(s.replace(old, new, 1))

# The resources are in the bundle, not in a fixed install directory.
edit('src/wxCatapultApp.cpp',
     '#else\n\treturn RESOURCEDIR;\n#endif',
     '#elif defined(__WXOSX__)\n'
     '\treturn wxStandardPaths::Get().GetResourcesDir() + wxT("/resources");\n'
     '#else\n\treturn RESOURCEDIR;\n#endif')
edit('src/wxCatapultApp.cpp', '#include', '#include <wx/stdpaths.h>\n#include')

# Where openMSX is on a Mac (first guess of the configuration dialog).
edit('build/custom.mk', '/opt/openMSX/bin/openmsx',
     '/Applications/openMSX.app/Contents/MacOS/openmsx')
edit('build/custom.mk', '/opt/openMSX/share',
     '/Applications/openMSX.app/Contents/Resources/share')

# Obsolete linker option.
edit('build/platform-darwin.mk', 'LINK_FLAGS+=-bind_at_load', '')
