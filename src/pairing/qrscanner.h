#pragma once

#include <QObject>
#include <QPointer>
#include <QVideoSink>

// Decodes QR codes from camera frames with zxing-cpp, off the main thread. A frame is
// taken only when the previous decode has finished, so a slow phone skips frames
// rather than queueing them.
class QrScanner : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVideoSink* videoSink READ videoSink WRITE setVideoSink NOTIFY videoSinkChanged)

public:
    using QObject::QObject;

    QVideoSink* videoSink() const { return m_sink; }
    void setVideoSink(QVideoSink* sink);

signals:
    void videoSinkChanged();
    void decoded(const QString& text);

private:
    void onFrame(const QVideoFrame& frame);

    QPointer<QVideoSink> m_sink;
    bool m_decoding = false;
};
