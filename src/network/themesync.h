#pragma once

#include <QObject>
#include <QVariantMap>

class DecenzaSession;

// Decenza's active palette and font sizes, from the web session's appearance: the values
// its Wasm client renders with. The last ones are kept, so Pocket opens in Decenza's theme.
class ThemeSync : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantMap colors READ colors NOTIFY changed)
    Q_PROPERTY(QVariantMap fonts READ fonts NOTIFY changed)

public:
    explicit ThemeSync(DecenzaSession* session, QObject* parent = nullptr);

    QVariantMap colors() const { return m_colors; }
    QVariantMap fonts() const { return m_fonts; }

signals:
    void changed();

private:
    void read();

    DecenzaSession* m_session;
    QVariantMap m_colors;
    QVariantMap m_fonts;
};
