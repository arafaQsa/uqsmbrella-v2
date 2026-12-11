#!/usr/bin/env python3
"""
يولّد ملفات Gradle الحساسة للإصدارات من قالب Flutter المثبّت (flutter create)،
ثم يعيد تطبيق تعديلات uqsmbrella عليها:

  1. compileSdk = 35 (أو UQ_COMPILE_SDK)  /  minSdk = 24  /  targetSdk = 35  في app/build.gradle.kts
  2. مرآة Google لـ Maven Central داخل settings.gradle.kts و build.gradle.kts
  3. فرض compileSdk على كل مكتبات الإضافات عبر plugins.withId("com.android.library")
  4. عامل Gradle واحد (org.gradle.workers.max=1) لتفادي 429
  5. تعبئة الملفات الناقصة (gradlew، أيقونات PNG ...) دون المساس بملفاتنا

لماذا؟ لأن إصدارات AGP/Gradle/Kotlin التي يشترطها Flutter تتغير مع كل إصدار؛
أخذها من القالب نفسه يضمن التوافق دائماً.

الاستخدام:
    python3 tool/sync_android_template.py                 # يشغّل flutter create تلقائياً
    python3 tool/sync_android_template.py --template-dir DIR   # قالب جاهز (للاختبار)
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import tempfile
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"

MIRROR = 'maven("https://maven-central.storage-download.googleapis.com/maven2/")'
COMPILE_SDK_EXPR = '(System.getenv("UQ_COMPILE_SDK") ?: "35").toInt()'

ROOT_FRAGMENT = '''\
import com.android.build.api.variant.LibraryAndroidComponentsExtension

// BEGIN uqsmbrella: compileSdk لكل مكتبات الإضافات ---------------------------
// نستخدم plugins.withId (وليس afterEvaluate الذي يفشل لأن المشاريع تُقيَّم مبكراً)،
// ونطبّق القيم داخل finalizeDsl كي لا تُستبدل بقيم build.gradle الخاصة بكل إضافة.
// هذه الكتلة يجب أن تسبق evaluationDependsOn الموجودة في القالب.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<LibraryAndroidComponentsExtension>("androidComponents") {
            finalizeDsl { lib ->
                lib.compileSdk = (System.getenv("UQ_COMPILE_SDK") ?: "35").toInt()
                val currentMin = lib.defaultConfig.minSdk ?: 1
                if (currentMin < 24) {
                    lib.defaultConfig.minSdk = 24
                }
                // إضافات قديمة بلا namespace (مطلوب في AGP 8+).
                if (lib.namespace.isNullOrEmpty()) {
                    lib.namespace = project.group.toString().ifEmpty {
                        "dev.uqsmbrella.${project.name.replace('-', '_')}"
                    }
                }
            }
        }
    }
}
// END uqsmbrella ---------------------------------------------------------------
'''

GRADLE_PROPERTY_OVERRIDES = {
    "android.useAndroidX": "true",
    # عامل واحد فقط لتقليل الطلبات المتزامنة على Maven (تفادي 429).
    "org.gradle.workers.max": "1",
    "org.gradle.parallel": "false",
}


def die(msg: str) -> None:
    print(f"[sync_android_template] ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def log(msg: str) -> None:
    print(f"[sync_android_template] {msg}")


def sub_exactly_once(pattern: str, repl, text: str, what: str) -> str:
    new, n = re.subn(pattern, repl, text, flags=re.M)
    if n != 1:
        die(f"expected exactly one match for {what}, found {n}. "
            f"قالب Flutter الحالي يختلف عمّا يتوقعه السكربت.")
    return new


def add_mirror(text: str, what: str) -> str:
    if MIRROR in text:
        return text
    if "mavenCentral()" not in text:
        die(f"mavenCentral() not found in {what}")

    def on_own_line(m: re.Match) -> str:
        indent = m.group(1)
        return f"{indent}{MIRROR}\n{indent}mavenCentral()"

    new, n = re.subn(r"^([ \t]*)mavenCentral\(\)", on_own_line, text, flags=re.M)
    if n == 0:
        # كل المستودعات في سطر واحد.
        new = text.replace("mavenCentral()", f"{MIRROR}; mavenCentral()")
    return new


def merge_gradle_properties(template_text: str) -> str:
    lines = template_text.splitlines()
    remaining = dict(GRADLE_PROPERTY_OVERRIDES)
    out: list[str] = []
    for line in lines:
        key = line.split("=", 1)[0].strip() if "=" in line and not line.lstrip().startswith("#") else None
        if key in remaining:
            out.append(f"{key}={remaining.pop(key)}")
        else:
            out.append(line)
    if remaining:
        out.append("")
        out.append("# uqsmbrella")
        out.extend(f"{k}={v}" for k, v in remaining.items())
    return "\n".join(out).rstrip("\n") + "\n"


def patch_app_gradle(text: str) -> str:
    text = sub_exactly_once(
        r"^(\s*)compileSdk\s*=.*$",
        lambda m: f"{m.group(1)}compileSdk = {COMPILE_SDK_EXPR}",
        text,
        "compileSdk",
    )
    text = sub_exactly_once(
        r"^(\s*)minSdk\s*=.*$",
        lambda m: f"{m.group(1)}minSdk = 24",
        text,
        "minSdk",
    )
    if re.search(r"^\s*targetSdk\s*=", text, flags=re.M):
        text = sub_exactly_once(
            r"^(\s*)targetSdk\s*=.*$",
            lambda m: f"{m.group(1)}targetSdk = 35",
            text,
            "targetSdk",
        )
    else:
        text = sub_exactly_once(
            r"^(\s*)minSdk = 24$",
            lambda m: f"{m.group(1)}minSdk = 24\n{m.group(1)}targetSdk = 35",
            text,
            "targetSdk insertion",
        )
    if "com.arafa.uqsmbrella" not in text:
        die("namespace/applicationId com.arafa.uqsmbrella not found in app/build.gradle.kts")
    return text


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--template-dir", help="مجلد مشروع/قالب جاهز (يحوي android/) بدل تشغيل flutter create")
    args = ap.parse_args()

    tmp_holder = None
    if args.template_dir:
        base = Path(args.template_dir)
    else:
        if shutil.which("flutter") is None:
            die("flutter غير موجود في PATH")
        tmp_holder = tempfile.TemporaryDirectory()
        base = Path(tmp_holder.name) / "scaffold"
        log("running flutter create to obtain the current Android template ...")
        subprocess.run(
            ["flutter", "create", "--platforms=android", "--org", "com.arafa",
             "--project-name", "uqsmbrella", str(base)],
            check=True,
        )
    tmpl = base / "android"

    for rel in ("settings.gradle.kts", "build.gradle.kts", "app/build.gradle.kts",
                "gradle/wrapper/gradle-wrapper.properties"):
        if not (tmpl / rel).is_file():
            die(f"template file missing: android/{rel}")

    # 1) نملأ الملفات الناقصة فقط (gradlew، أيقونات PNG، ...).
    copied = 0
    for src in tmpl.rglob("*"):
        if not src.is_file():
            continue
        rel = src.relative_to(tmpl)
        dst = ANDROID / rel
        if not dst.exists():
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
            copied += 1
    log(f"filled {copied} missing file(s) from the template")

    # نحذف نسخ القالب التي تُغطّي خلفية الإطلاق الداكنة الخاصة بنا.
    for rel in ("app/src/main/res/drawable-v21", "app/src/main/res/values-night"):
        shutil.rmtree(ANDROID / rel, ignore_errors=True)

    # 2) ملفات حساسة للإصدارات: من القالب + تعديلاتنا.
    shutil.copy2(
        tmpl / "gradle/wrapper/gradle-wrapper.properties",
        ANDROID / "gradle/wrapper/gradle-wrapper.properties",
    )

    settings = add_mirror((tmpl / "settings.gradle.kts").read_text(encoding="utf-8"),
                          "settings.gradle.kts")
    (ANDROID / "settings.gradle.kts").write_text(settings, encoding="utf-8")

    root_tmpl = add_mirror((tmpl / "build.gradle.kts").read_text(encoding="utf-8"),
                           "build.gradle.kts")
    (ANDROID / "build.gradle.kts").write_text(ROOT_FRAGMENT + "\n" + root_tmpl, encoding="utf-8")

    app = patch_app_gradle((tmpl / "app/build.gradle.kts").read_text(encoding="utf-8"))
    (ANDROID / "app/build.gradle.kts").write_text(app, encoding="utf-8")

    props_path = tmpl / "gradle.properties"
    props = props_path.read_text(encoding="utf-8") if props_path.is_file() else ""
    (ANDROID / "gradle.properties").write_text(merge_gradle_properties(props), encoding="utf-8")

    log("done. Gradle files now match this Flutter version + uqsmbrella customizations.")
    if tmp_holder:
        tmp_holder.cleanup()


if __name__ == "__main__":
    main()
