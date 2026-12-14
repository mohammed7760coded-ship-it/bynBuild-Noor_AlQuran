#!/usr/bin/env python3
"""يُشغَّل في CI بعد `flutter create` ليضيف صلاحيات ومكوّنات أندرويد التي تحتاجها الحزم:
- just_audio_background: خدمة التشغيل في الخلفية + MediaButtonReceiver + AudioServiceActivity
- flutter_local_notifications: مستقبِلات الجدولة وإعادة الجدولة بعد إعادة التشغيل + صلاحيات الأذان والمنبّه الدقيق
- geolocator: صلاحيات الموقع
- speech_to_text: إذن المايكروفون + queries لخدمة التعرف على الكلام
- INTERNET: غير موجودة في manifest الإصدار الافتراضي (لازمة للتلاوة والتفسير)
- core library desugaring: مطلوب لـ flutter_local_notifications
- NoorActivity.kt: جسر أصلي لتسجيل صوت الأذان الخارجي (يختاره المستخدم) في MediaStore
يفشل بوضوح (exit 1) إن لم يجد ما يعدّله، كي لا يُبنى APK ناقص بصمت.
"""
import pathlib
import re
import sys

APP = pathlib.Path("android/app")
MANIFEST = APP / "src/main/AndroidManifest.xml"

PERMISSIONS = [
    "android.permission.INTERNET",
    "android.permission.WAKE_LOCK",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.USE_EXACT_ALARM",
    "android.permission.USE_FULL_SCREEN_INTENT",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.VIBRATE",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.RECORD_AUDIO",
]

COMPONENTS = """
        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>
        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </receiver>
        <receiver
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"
            android:exported="false" />
        <receiver
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"
            android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
"""


def fail(msg: str) -> None:
    print(f"::error::{msg}")
    sys.exit(1)


def patch_manifest() -> None:
    s = MANIFEST.read_text(encoding="utf-8")

    if "<application" not in s or "</application>" not in s:
        fail("AndroidManifest.xml: لم يُعثر على وسم application")

    missing = [p for p in PERMISSIONS if f'android:name="{p}"' not in s]
    perms = "".join(f'    <uses-permission android:name="{p}" />\n' for p in missing)
    # أندرويد ١١+: لازم للإعلان عن خدمة التعرف على الكلام (التسميع الصوتي)
    if "android.speech.RecognitionService" not in s:
        perms += (
            "    <queries>\n"
            "        <intent>\n"
            '            <action android:name="android.speech.RecognitionService" />\n'
            "        </intent>\n"
            "    </queries>\n"
        )
    s = s.replace("<application", perms + "    <application", 1)

    if 'android:name=".MainActivity"' not in s and ".NoorActivity" not in s:
        fail("AndroidManifest.xml: لم يُعثر على MainActivity")
    # NoorActivity ترث AudioServiceActivity وتضيف جسر صوت الأذان الخارجي
    s = s.replace('android:name=".MainActivity"', 'android:name=".NoorActivity"', 1)

    if 'com.ryanheise.audioservice.AudioService"' not in s:
        s = s.replace("</application>", COMPONENTS + "    </application>", 1)

    MANIFEST.write_text(s, encoding="utf-8")
    print("patched manifest")


def copy_kotlin() -> None:
    src = pathlib.Path("native/kotlin/NoorActivity.kt")
    dst_dir = APP / "src/main/kotlin/com/noor/noor_quran"
    if not src.exists():
        fail("native/kotlin/NoorActivity.kt غير موجود")
    if not dst_dir.exists():
        fail(f"{dst_dir} غير موجود (تأكد أن --org com.noor و --project-name noor_quran)")
    (dst_dir / "NoorActivity.kt").write_text(src.read_text(encoding="utf-8"), encoding="utf-8")
    print("copied NoorActivity.kt")


def patch_gradle() -> None:
    kts = APP / "build.gradle.kts"
    groovy = APP / "build.gradle"

    if kts.exists():
        t = kts.read_text(encoding="utf-8")
        if "isCoreLibraryDesugaringEnabled" not in t:
            t, n = re.subn(
                r"(compileOptions\s*\{)",
                r"\1\n        isCoreLibraryDesugaringEnabled = true",
                t,
                count=1,
            )
            if n == 0:
                fail("build.gradle.kts: لم يُعثر على compileOptions")
        if "desugar_jdk_libs" not in t:
            t += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        kts.write_text(t, encoding="utf-8")
        print("patched build.gradle.kts")
    elif groovy.exists():
        t = groovy.read_text(encoding="utf-8")
        if "coreLibraryDesugaringEnabled" not in t:
            t, n = re.subn(
                r"(compileOptions\s*\{)",
                r"\1\n        coreLibraryDesugaringEnabled true",
                t,
                count=1,
            )
            if n == 0:
                fail("build.gradle: لم يُعثر على compileOptions")
        if "desugar_jdk_libs" not in t:
            t += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
        groovy.write_text(t, encoding="utf-8")
        print("patched build.gradle")
    else:
        fail("لم يُعثر على android/app/build.gradle(.kts)")


if __name__ == "__main__":
    patch_manifest()
    copy_kotlin()
    patch_gradle()
