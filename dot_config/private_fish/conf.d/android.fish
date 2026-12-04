# Android SDK (Homebrew android-commandlinetools)
if test -d /opt/homebrew/share/android-commandlinetools
    set -gx ANDROID_HOME /opt/homebrew/share/android-commandlinetools
    set -gx ANDROID_SDK_ROOT $ANDROID_HOME
    fish_add_path $ANDROID_HOME/emulator $ANDROID_HOME/platform-tools
end
