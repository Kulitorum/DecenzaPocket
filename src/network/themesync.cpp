#include "network/themesync.h"

#include "network/decenzasession.h"

#include <QSettings>

namespace {
constexpr char kColorsKey[] = "theme/colors";
constexpr char kFontsKey[] = "theme/fonts";
}

ThemeSync::ThemeSync(DecenzaSession* session, QObject* parent)
    : QObject(parent), m_session(session)
{
    QSettings settings;
    m_colors = settings.value(kColorsKey).toMap();
    m_fonts = settings.value(kFontsKey).toMap();
    connect(session, &DecenzaSession::appearanceChanged, this, &ThemeSync::read);
}

void ThemeSync::read()
{
    const QVariantMap appearance = m_session->appearance();
    const QVariantMap colors = appearance.value(QStringLiteral("themeInputs")).toMap()
                                   .value(QStringLiteral("customThemeColors")).toMap();
    const QVariantMap fonts = appearance.value(QStringLiteral("fontSizes")).toMap();
    if (colors.isEmpty() || (colors == m_colors && fonts == m_fonts))
        return;
    m_colors = colors;
    m_fonts = fonts;
    QSettings settings;
    settings.setValue(kColorsKey, m_colors);
    settings.setValue(kFontsKey, m_fonts);
    emit changed();
}
