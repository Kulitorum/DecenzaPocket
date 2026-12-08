cmake_minimum_required(VERSION 3.21)
project(DecenzaPocket VERSION 1.0.2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(VERSION_CODE_FILE "${CMAKE_SOURCE_DIR}/versioncode.txt")
set(VERSION_HEADER "${CMAKE_BINARY_DIR}/version.h")

file(READ "${VERSION_CODE_FILE}" CURRENT_VERSION_CODE)
string(STRIP "${CURRENT_VERSION_CODE}" CURRENT_VERSION_CODE)

configure_file(
    "${CMAKE_SOURCE_DIR}/src/version.h.in"
    "${VERSION_HEADER}"
    @ONLY
)

# qt-version.txt is the only place the Qt version is written; CI reads it too.
file(READ "${CMAKE_SOURCE_DIR}/qt-version.txt" POCKET_QT_VERSION)
string(STRIP "${POCKET_QT_VERSION}" POCKET_QT_VERSION)
if(NOT POCKET_QT_VERSION MATCHES "^[0-9]+\\.[0-9]+\\.[0-9]+$")
    message(FATAL_ERROR "qt-version.txt must hold one Qt version as MAJOR.MINOR.PATCH; got '${POCKET_QT_VERSION}'.")
endif()
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/qt-version.txt")

find_package(Qt6 ${POCKET_QT_VERSION} REQUIRED COMPONENTS
    Core Gui Qml Quick QuickControls2 Network Multimedia Svg WebView
)

qt_standard_project_setup(REQUIRES 6.8)

set(SOURCES
    src/main.cpp
    src/core/nativebridge.h
    src/core/notificationmanager.h
    src/core/notificationmanager.cpp
    src/network/pocketclient.h
    src/network/pocketclient.cpp
    src/pairing/qrscanner.h
    src/pairing/qrscanner.cpp
)

if(ANDROID)
    list(APPEND SOURCES src/core/nativebridge_android.cpp)
elseif(IOS)
    # The store and ready estimate in ios/Shared are compiled into the widget too (project.yml).
    enable_language(Swift)
    # Qt 6.12.1 puts "-idirafter <include>" on Qt6::Platform for every language
    # (qtbase/cmake/QtPlatformTargetHelpers.cmake:29-30), and swiftc rejects it.
    # Keep it off Swift. QTBUG: to be filed.
    get_target_property(_pocket_platform_opts Qt6::Platform INTERFACE_COMPILE_OPTIONS)
    if(_pocket_platform_opts)
        list(TRANSFORM _pocket_platform_opts
            REPLACE "^(SHELL:-idirafter .*)$" "$<$<NOT:$<COMPILE_LANGUAGE:Swift>>:\\1>")
        set_target_properties(Qt6::Platform PROPERTIES
            INTERFACE_COMPILE_OPTIONS "${_pocket_platform_opts}")
    endif()
    list(APPEND SOURCES
        src/core/nativebridge_ios.mm
        ios/PocketBridge.swift
        ios/Shared/PocketStore.swift
        ios/Shared/ReadyEstimate.swift
    )
else()
    list(APPEND SOURCES src/core/nativebridge_stub.cpp)
endif()

# QR decoding for pairing. Readers only: Pocket never draws a code.
include(FetchContent)
set(ZXING_READERS ON CACHE BOOL "" FORCE)
set(ZXING_WRITERS OFF CACHE STRING "" FORCE)
set(ZXING_EXAMPLES OFF CACHE BOOL "" FORCE)
set(ZXING_C_API OFF CACHE BOOL "" FORCE)
FetchContent_Declare(
    zxing
    GIT_REPOSITORY https://github.com/zxing-cpp/zxing-cpp.git
    GIT_TAG v2.3.0
    GIT_SHALLOW TRUE
)
set(_pocket_shared_libs ${BUILD_SHARED_LIBS})
set(BUILD_SHARED_LIBS OFF)
FetchContent_MakeAvailable(zxing)
set(BUILD_SHARED_LIBS ${_pocket_shared_libs})

qt_add_executable(DecenzaPocket ${SOURCES})

# Resources
qt_add_resources(DecenzaPocket "sounds"
    PREFIX "/"
    FILES
        resources/sounds/speech.wav
)

qt_add_resources(DecenzaPocket "icons"
    PREFIX "/"
    FILES
        resources/icons/back.svg
        resources/icons/settings.svg
)

qt_add_resources(DecenzaPocket "qml"
    PREFIX "/qml"
    BASE "qml"
    FILES
        qml/qmldir
        qml/Main.qml
        qml/Theme.qml
        qml/PocketButton.qml
        qml/PairingPage.qml
        qml/MainPage.qml
        qml/SettingsPage.qml
        qml/BottomBar.qml
)

target_include_directories(DecenzaPocket PRIVATE
    ${CMAKE_BINARY_DIR}
    ${CMAKE_SOURCE_DIR}/src
)

target_link_libraries(DecenzaPocket PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
    Qt6::Network Qt6::Multimedia Qt6::Svg Qt6::WebView
    ZXing::ZXing
)

set_target_properties(DecenzaPocket PROPERTIES
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_SOURCE_DIR}/android"
    # The only place the compile platform is written; android/build.gradle and CI read it.
    QT_ANDROID_COMPILE_SDK_VERSION "android-37.0"
)

if(ANDROID)
    # OpenSSL for TLS (HTTPS to the Tailscale Funnel)
    FetchContent_Declare(
        android_openssl
        DOWNLOAD_EXTRACT_TIMESTAMP true
        URL https://github.com/KDAB/android_openssl/archive/refs/heads/master.zip
    )
    FetchContent_MakeAvailable(android_openssl)
    include(${android_openssl_SOURCE_DIR}/android_openssl.cmake)
    add_android_openssl_libraries(DecenzaPocket)

    set(ANDROID_VERSION_NAME "${CMAKE_PROJECT_VERSION}")
    set(ANDROID_VERSION_CODE "${CURRENT_VERSION_CODE}")
    configure_file(
        "${CMAKE_SOURCE_DIR}/android/AndroidManifest.xml.in"
        "${CMAKE_SOURCE_DIR}/android/AndroidManifest.xml"
        @ONLY
    )
endif()

if(IOS)
    # Bundle ID, App Group and team can be overridden for local dev builds, since Apple
    # ties the App ID and App Group to one team:
    #   cmake ... -DIOS_BUNDLE_ID=com.yourname.decenzapocket -DIOS_DEVELOPMENT_TEAM=YOURTEAMID
    # The App Group follows the bundle ID unless IOS_APP_GROUP is given. The widget
    # (ios/PowerWidget/project.yml) is built by CI only and keeps the defaults.
    if(NOT IOS_BUNDLE_ID)
        set(IOS_BUNDLE_ID "io.github.kulitorum.decenzapocket")
    endif()
    if(NOT IOS_APP_GROUP)
        set(IOS_APP_GROUP "group.${IOS_BUNDLE_ID}")
    endif()
    set_target_properties(DecenzaPocket PROPERTIES
        MACOSX_BUNDLE_GUI_IDENTIFIER "${IOS_BUNDLE_ID}"
        XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "${IOS_BUNDLE_ID}"
        XCODE_ATTRIBUTE_POCKET_APP_GROUP "${IOS_APP_GROUP}"
        MACOSX_BUNDLE_BUNDLE_VERSION "${CURRENT_VERSION_CODE}"
        MACOSX_BUNDLE_SHORT_VERSION_STRING "${CMAKE_PROJECT_VERSION}"
        MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/ios/Info.plist"
        XCODE_ATTRIBUTE_ASSETCATALOG_COMPILER_APPICON_NAME "AppIcon"
        XCODE_ATTRIBUTE_MARKETING_VERSION "${CMAKE_PROJECT_VERSION}"
        XCODE_ATTRIBUTE_CURRENT_PROJECT_VERSION "${CURRENT_VERSION_CODE}"
    )

    set_target_properties(DecenzaPocket PROPERTIES
        XCODE_ATTRIBUTE_CODE_SIGN_ENTITLEMENTS "${CMAKE_CURRENT_SOURCE_DIR}/ios/DecenzaPocket.entitlements"
    )
    if(IOS_DEVELOPMENT_TEAM)
        set_target_properties(DecenzaPocket PROPERTIES
            XCODE_ATTRIBUTE_DEVELOPMENT_TEAM "${IOS_DEVELOPMENT_TEAM}"
        )
    endif()

    # Add iOS asset catalog for app icon
    target_sources(DecenzaPocket PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/Assets.xcassets"
    )
    set_source_files_properties(
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/Assets.xcassets"
        PROPERTIES MACOSX_PACKAGE_LOCATION Resources
    )
    # Add privacy manifest (required for App Store since spring 2024)
    target_sources(DecenzaPocket PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/PrivacyInfo.xcprivacy"
    )
    set_source_files_properties(
        "${CMAKE_CURRENT_SOURCE_DIR}/ios/PrivacyInfo.xcprivacy"
        PROPERTIES MACOSX_PACKAGE_LOCATION Resources
    )

    # Use native AVFoundation backend only (no FFmpeg)
    qt_import_plugins(DecenzaPocket
        INCLUDE_BY_TYPE multimedia Qt6::QDarwinMediaPlugin
        INCLUDE_BY_TYPE imageformats Qt6::QWebpPlugin Qt6::QSvgPlugin
    )

    set_target_properties(DecenzaPocket PROPERTIES XCODE_ATTRIBUTE_SWIFT_VERSION "5.0")

    target_link_libraries(DecenzaPocket PRIVATE
        "-framework AVFoundation"
        "-framework CoreAudio"
        "-framework AudioToolbox"
        "-framework Security"
        "-framework UserNotifications"
        "-framework WidgetKit"
    )
endif()
