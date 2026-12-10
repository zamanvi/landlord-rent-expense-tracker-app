"""Turns on core library desugaring in the generated android/app Gradle file.

flutter_local_notifications needs it (the build fails at checkDebugAarMetadata
without it). Handles both the Kotlin DSL and the Groovy template.
"""
import pathlib
import re
import sys

LIB = "com.android.tools:desugar_jdk_libs:2.1.4"

kts = pathlib.Path("android/app/build.gradle.kts")
groovy = pathlib.Path("android/app/build.gradle")

if kts.exists():
    path, is_kts = kts, True
elif groovy.exists():
    path, is_kts = groovy, False
else:
    sys.exit("No android/app Gradle file found")

text = path.read_text()
if "desugar_jdk_libs" in text:
    print("desugaring already configured")
    sys.exit(0)

flag = "isCoreLibraryDesugaringEnabled = true" if is_kts else "coreLibraryDesugaringEnabled true"
dep = f'    coreLibraryDesugaring("{LIB}")' if is_kts else f"    coreLibraryDesugaring '{LIB}'"

if "compileOptions" in text:
    text, n = re.subn(r"(compileOptions\s*\{)", r"\1\n        " + flag, text, count=1)
else:
    text, n = re.subn(r"(android\s*\{)", r"\1\n    compileOptions {\n        " + flag + "\n    }", text, count=1)
if n != 1:
    sys.exit("Could not add the desugaring flag")

if re.search(r"^dependencies\s*\{", text, re.M):
    text = re.sub(r"^(dependencies\s*\{)", r"\1\n" + dep, text, count=1, flags=re.M)
else:
    text += "\ndependencies {\n" + dep + "\n}\n"

path.write_text(text)
print("desugaring enabled in", path)
